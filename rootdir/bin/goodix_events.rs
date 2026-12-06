// SPDX-License-Identifier: Apache-2.0

//! Removes the input event node for the `uinput-goodix` device when present.

use std::fs;
use std::io::{self, ErrorKind};
use std::path::Path;

fn goodix_event(devices: &str) -> Option<&str> {
    for device in devices.split("\n\n") {
        if !device.lines().any(|line| line == "N: Name=\"uinput-goodix\"") {
            continue;
        }
        for line in device.lines().filter_map(|line| line.strip_prefix("H: Handlers=")) {
            for handler in line.split_ascii_whitespace() {
                if let Some(number) = handler.strip_prefix("event") {
                    if !number.is_empty() && number.bytes().all(|byte| byte.is_ascii_digit()) {
                        return Some(handler);
                    }
                }
            }
        }
    }
    None
}

fn main() -> io::Result<()> {
    let devices = fs::read_to_string("/proc/bus/input/devices")?;
    if let Some(event) = goodix_event(&devices) {
        match fs::remove_file(Path::new("/dev/input").join(event)) {
            Err(err) if err.kind() == ErrorKind::NotFound => {}
            result => result?,
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn handlers_belong_to_the_named_device() {
        let devices = "N: Name=\"uinput-goodix\"\nH: Handlers=kbd\n\nN: Name=\"touch\"\nH: Handlers=event3\n";
        assert_eq!(goodix_event(devices), None);
        let goodix = "N: Name=\"uinput-goodix\"\nH: Handlers=event../3 kbd event12\n";
        assert_eq!(goodix_event(goodix), Some("event12"));
    }
}
