// Windows pipe owner DACL and peer PID checks adapted from FlClash v0.9.7.
// Upstream: plugins/native/rust/src/ipc/access.rs and ipc/server.rs.
use anyhow::{anyhow, bail, Context, Result};
use interprocess::local_socket::{tokio::prelude::*, GenericFilePath, ListenerOptions};
use interprocess::os::windows::local_socket::ListenerOptionsExt;
use std::io;
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};

const PIPE_PREFIX: &str = r"\\.\pipe\MiliCore_";

pub fn is_core_pipe(address: &str) -> bool {
    address.strip_prefix(PIPE_PREFIX).is_some_and(|suffix| {
        suffix.len() == 32 && suffix.bytes().all(|byte| byte.is_ascii_hexdigit())
    })
}

pub async fn bridge(address: &str) -> Result<()> {
    if !is_core_pipe(address) {
        bail!("invalid core pipe address");
    }
    let listener = ListenerOptions::new()
        .name(address.to_fs_name::<GenericFilePath>()?)
        .try_overwrite(false)
        .security_descriptor(windows_owner_sd()?)
        .create_tokio()?;
    let mut input = BufReader::new(tokio::io::stdin());
    let mut output = tokio::io::stdout();
    output.write_all(b"READY\n").await?;
    output.flush().await?;

    let mut pid = String::new();
    tokio::time::timeout(Duration::from_secs(20), input.read_line(&mut pid)).await??;
    let pid: u32 = pid.trim().parse().context("invalid core process ID")?;
    let stream = tokio::time::timeout(Duration::from_secs(8), async {
        loop {
            let peer = listener.accept().await?;
            if peer
                .peer_creds()?
                .pid()
                .and_then(|value| u32::try_from(value).ok())
                == Some(pid)
            {
                return Ok::<_, io::Error>(peer);
            }
        }
    })
    .await
    .map_err(|_| anyhow!("core pipe connection timed out"))??;
    output.write_all(b"CONNECTED\n").await?;
    output.flush().await?;

    // The existing Mihomo RPC uses newline-delimited JSON. The bridge leaves
    // that wire format untouched while replacing its Windows TCP transport.
    let (mut reader, mut writer) = tokio::io::split(stream);
    tokio::select! {
        result = tokio::io::copy(&mut input, &mut writer) => { result?; }
        result = tokio::io::copy(&mut reader, &mut output) => { result?; }
    }
    Ok(())
}

fn windows_owner_sd(
) -> io::Result<interprocess::os::windows::security_descriptor::SecurityDescriptor> {
    use interprocess::os::windows::security_descriptor::{
        AsSecurityDescriptorExt as _, BorrowedSecurityDescriptor,
    };
    use std::ffi::c_void;
    use std::ptr::null_mut;
    use windows_sys::Win32::Foundation::{CloseHandle, LocalFree, HANDLE};
    use windows_sys::Win32::Security::Authorization::{
        ConvertSidToStringSidW, ConvertStringSecurityDescriptorToSecurityDescriptorW,
        SDDL_REVISION_1,
    };
    use windows_sys::Win32::Security::{
        GetTokenInformation, TokenUser, PSECURITY_DESCRIPTOR, TOKEN_QUERY, TOKEN_USER,
    };
    use windows_sys::Win32::System::Threading::{GetCurrentProcess, OpenProcessToken};

    unsafe {
        let mut token: HANDLE = null_mut();
        if OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mut token) == 0 {
            return Err(io::Error::last_os_error());
        }
        let sid_result = (|| -> io::Result<String> {
            let mut len = 0u32;
            GetTokenInformation(token, TokenUser, null_mut(), 0, &mut len);
            if len == 0 {
                return Err(io::Error::last_os_error());
            }
            let mut buf = vec![0u64; (len as usize).div_ceil(8)];
            if GetTokenInformation(token, TokenUser, buf.as_mut_ptr().cast(), len, &mut len) == 0 {
                return Err(io::Error::last_os_error());
            }
            let user = &*(buf.as_ptr() as *const TOKEN_USER);
            let mut wide_sid: *mut u16 = null_mut();
            if ConvertSidToStringSidW(user.User.Sid, &mut wide_sid) == 0 {
                return Err(io::Error::last_os_error());
            }
            let mut n = 0usize;
            while *wide_sid.add(n) != 0 {
                n += 1;
            }
            let text = String::from_utf16_lossy(std::slice::from_raw_parts(wide_sid, n));
            LocalFree(wide_sid.cast());
            Ok(text)
        })();
        CloseHandle(token);
        let owner_sid = sid_result?;
        let sddl = format!("D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;{owner_sid})");
        let wide_sddl: Vec<u16> = sddl.encode_utf16().chain(std::iter::once(0)).collect();
        let mut raw_sd: PSECURITY_DESCRIPTOR = null_mut();
        if ConvertStringSecurityDescriptorToSecurityDescriptorW(
            wide_sddl.as_ptr(),
            SDDL_REVISION_1,
            &mut raw_sd,
            null_mut(),
        ) == 0
        {
            return Err(io::Error::last_os_error());
        }
        let owned = BorrowedSecurityDescriptor::from_ptr(raw_sd as *const c_void).to_owned_sd();
        LocalFree(raw_sd);
        owned
    }
}
