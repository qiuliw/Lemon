use crate::service::hub::run_service;

use std::ffi::OsString;
use std::io;
use std::os::windows::process::CommandExt;
use std::path::PathBuf;
use std::process::Command;
use windows_sys::Win32::System::SystemInformation::GetSystemDirectoryW;

use std::time::Duration;

use tokio::runtime::Runtime;

use windows_service::{
    define_windows_service,
    service::{
        ServiceControl, ServiceControlAccept, ServiceExitCode, ServiceState, ServiceStatus,
        ServiceType,
    },
    service_control_handler::{self, ServiceControlHandlerResult},
    service_dispatcher, Result,
};

const SERVICE_NAME: &str = "MiliHelperService";

const SERVICE_TYPE: ServiceType = ServiceType::OWN_PROCESS;

/// Runs only from the user's elevated TUN installation request.
pub fn allow_loopback() -> anyhow::Result<()> {
    let mut directory = [0u16; 260];
    let len =
        unsafe { GetSystemDirectoryW(directory.as_mut_ptr(), directory.len() as u32) } as usize;
    if len == 0 || len >= directory.len() {
        return Err(io::Error::last_os_error().into());
    }
    let system = PathBuf::from(String::from_utf16(&directory[..len])?);
    let helper = std::env::current_exe()?;
    super::firewall::allow_helper(&helper, |arguments| {
        let status = Command::new(system.join("netsh.exe"))
            .args(arguments)
            .creation_flags(0x0800_0000)
            .status()?;
        if status.success() {
            Ok(())
        } else {
            Err(io::Error::other(
                "Windows Firewall rejected the helper rule",
            ))
        }
    })?;
    Ok(())
}

pub fn main() -> Result<()> {
    start_service()
}

pub fn start_service() -> Result<()> {
    service_dispatcher::start(SERVICE_NAME, serveice)
}

define_windows_service!(serveice, service_main);

pub fn service_main(_arguments: Vec<OsString>) {
    if let Ok(rt) = Runtime::new() {
        rt.block_on(async {
            let _ = run_windows_service().await;
        });
    }
}
async fn run_windows_service() -> anyhow::Result<()> {
    let status_handle = service_control_handler::register(
        SERVICE_NAME,
        move |event| -> ServiceControlHandlerResult {
            match event {
                ServiceControl::Interrogate => ServiceControlHandlerResult::NoError,
                ServiceControl::Stop => {
                    crate::service::hub::stop_managed_core();
                    std::process::exit(0)
                }
                _ => ServiceControlHandlerResult::NotImplemented,
            }
        },
    )?;

    status_handle.set_service_status(ServiceStatus {
        service_type: SERVICE_TYPE,
        current_state: ServiceState::Running,
        controls_accepted: ServiceControlAccept::STOP,
        exit_code: ServiceExitCode::Win32(0),
        checkpoint: 0,
        wait_hint: Duration::default(),
        process_id: None,
    })?;

    run_service().await
}
