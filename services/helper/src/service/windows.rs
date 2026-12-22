use crate::service::hub::run_service;
use anyhow::{bail, Context};

use std::ffi::{OsStr, OsString};
use std::io;
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use windows_sys::Win32::System::SystemInformation::GetSystemDirectoryW;

use std::time::{Duration, Instant};

use tokio::runtime::Runtime;

use windows_service::{
    define_windows_service,
    service::{
        Service, ServiceAccess, ServiceControl, ServiceControlAccept, ServiceErrorControl,
        ServiceExitCode, ServiceInfo, ServiceStartType, ServiceState, ServiceStatus, ServiceType,
    },
    service_control_handler::{self, ServiceControlHandlerResult},
    service_dispatcher,
    service_manager::{ServiceManager, ServiceManagerAccess},
    Result,
};

const SERVICE_NAME: &str = "MiliHelperService";

const SERVICE_TYPE: ServiceType = ServiceType::OWN_PROCESS;

/// Wait for the SCM to finish the previous operation before updating the service.
/// Adapted from FlClash v0.9.7's Windows helper registration.
fn wait_for_state(service: &Service, expected: ServiceState) -> anyhow::Result<()> {
    let deadline = Instant::now() + Duration::from_secs(10);
    while Instant::now() < deadline {
        if service.query_status()?.current_state == expected {
            return Ok(());
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    bail!("Mili helper did not reach the {expected:?} state")
}

pub fn install_service() -> anyhow::Result<()> {
    let helper = std::env::current_exe()?;
    let manager = ServiceManager::local_computer(
        None::<&str>,
        ServiceManagerAccess::CONNECT | ServiceManagerAccess::CREATE_SERVICE,
    )
    .context("open Windows service manager")?;
    let info = ServiceInfo {
        name: OsString::from(SERVICE_NAME),
        display_name: OsString::from(SERVICE_NAME),
        service_type: SERVICE_TYPE,
        start_type: ServiceStartType::AutoStart,
        error_control: ServiceErrorControl::Normal,
        executable_path: helper.clone(),
        launch_arguments: Vec::new(),
        dependencies: Vec::new(),
        account_name: None,
        account_password: None,
    };
    let access = ServiceAccess::QUERY_STATUS
        | ServiceAccess::START
        | ServiceAccess::STOP
        | ServiceAccess::CHANGE_CONFIG;
    let service = match manager.open_service(SERVICE_NAME, access) {
        Ok(service) => {
            match service.query_status()?.current_state {
                ServiceState::Stopped | ServiceState::StopPending => {}
                ServiceState::StartPending => {
                    wait_for_state(&service, ServiceState::Running)?;
                    service.stop()?;
                }
                _ => {
                    service.stop()?;
                }
            }
            wait_for_state(&service, ServiceState::Stopped)?;
            service.change_config(&info)?;
            service
        }
        Err(windows_service::Error::Winapi(error)) if error.raw_os_error() == Some(1060) => {
            manager.create_service(&info, access)?
        }
        Err(error) => return Err(error).context("open Mili helper service"),
    };
    allow_loopback(&helper)?;
    service.start::<&OsStr>(&[])?;
    wait_for_state(&service, ServiceState::Running)
}

fn allow_loopback(helper: &Path) -> anyhow::Result<()> {
    let mut directory = [0u16; 260];
    let len =
        unsafe { GetSystemDirectoryW(directory.as_mut_ptr(), directory.len() as u32) } as usize;
    if len == 0 || len >= directory.len() {
        return Err(io::Error::last_os_error().into());
    }
    let system = PathBuf::from(String::from_utf16(&directory[..len])?);
    super::firewall::allow_helper(helper, |arguments| {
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
    let (stop, mut shutdown) = tokio::sync::watch::channel(false);
    let status_handle = service_control_handler::register(
        SERVICE_NAME,
        move |event| -> ServiceControlHandlerResult {
            match event {
                ServiceControl::Interrogate => ServiceControlHandlerResult::NoError,
                ServiceControl::Stop => {
                    stop.send_replace(true);
                    ServiceControlHandlerResult::NoError
                }
                _ => ServiceControlHandlerResult::NotImplemented,
            }
        },
    )?;

    let status = |state, accepted, code| ServiceStatus {
        service_type: SERVICE_TYPE,
        current_state: state,
        controls_accepted: accepted,
        exit_code: ServiceExitCode::Win32(code),
        checkpoint: 0,
        wait_hint: Duration::default(),
        process_id: None,
    };
    status_handle.set_service_status(status(
        ServiceState::Running,
        ServiceControlAccept::STOP,
        0,
    ))?;
    let result = tokio::select! {
        result = run_service() => result,
        _ = shutdown.changed() => Ok(()),
    };
    crate::service::hub::stop_managed_core();
    status_handle.set_service_status(status(
        ServiceState::Stopped,
        ServiceControlAccept::empty(),
        u32::from(result.is_err()),
    ))?;
    result
}
