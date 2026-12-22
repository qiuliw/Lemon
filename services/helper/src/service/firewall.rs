// Adapted from FlClash v0.9.7 services/helper/src/service/firewall.rs.
use std::ffi::OsString;
use std::io::Result;
use std::path::Path;

const RULE_NAME: &str = "Mili-Helper-Localhost-TCP";

/// Deletes first: netsh adds another rule under a name that is already taken.
pub fn allow_helper(helper: &Path, mut netsh: impl FnMut(&[OsString]) -> Result<()>) -> Result<()> {
    let _ = netsh(&delete_arguments(helper));
    netsh(&add_arguments(helper))
}

/// netsh deletes every rule that matches, so the name alone would take other programs' rules.
fn delete_arguments(helper: &Path) -> Vec<OsString> {
    let mut program = OsString::from("program=");
    program.push(helper);
    let mut arguments: Vec<OsString> = ["advfirewall", "firewall", "delete", "rule"]
        .into_iter()
        .map(OsString::from)
        .collect();
    arguments.extend([format!("name={RULE_NAME}").into(), "dir=in".into(), program]);
    arguments
}

fn add_arguments(helper: &Path) -> Vec<OsString> {
    let mut arguments = delete_arguments(helper);
    arguments[2] = "add".into();
    let program = arguments.len() - 1;
    arguments.splice(
        program..program,
        [
            "action=allow",
            "enable=yes",
            "profile=any",
            "protocol=TCP",
            "localport=47891",
            "localip=127.0.0.1",
            "remoteip=127.0.0.1",
            "edge=no",
        ]
        .map(OsString::from),
    );
    arguments
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reinstalls_only_the_application_rule_and_allows_only_loopback() {
        let helper = Path::new(r"C:\Mili\MiliHelperService.exe");
        let mut calls = Vec::new();
        allow_helper(helper, |arguments| {
            calls.push(arguments.to_vec());
            Ok(())
        })
        .unwrap();
        assert_eq!(calls[0][2], "delete");
        assert_eq!(calls[1][2], "add");
        for flag in [
            "localip=127.0.0.1",
            "remoteip=127.0.0.1",
            "localport=47891",
            "protocol=TCP",
        ] {
            assert!(calls[1].contains(&OsString::from(flag)));
        }
        assert_eq!(calls[0].last(), calls[1].last());
    }
}
