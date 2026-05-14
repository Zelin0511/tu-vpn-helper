# TU Berlin VPN Helper

A small Windows helper for Cisco Secure Client / AnyConnect VPN login.

It is designed for the TU Berlin VPN flow where the fixed login details are repetitive, but the dynamic 2-factor authentication code must still be entered manually.

## What It Does

- Stores the VPN address, defaulting to `vpn.tu-berlin.de`
- Stores a TUB username
- Optionally stores the password encrypted for the current Windows user
- Opens Cisco Secure Client
- Fills the VPN gateway address and clicks Connect
- Fills the Cisco web login username and password
- Leaves the dynamic 2FA code for the user to enter manually
- Lets users calibrate click positions for different displays, scaling, and Cisco window layouts

## What It Does Not Do

- It does not bypass 2FA.
- It does not generate or store dynamic authentication codes.
- It does not send credentials to any server except the local Cisco Secure Client login flow.
- It does not include any user credentials in this repository.

## Requirements

- Windows
- PowerShell
- Cisco Secure Client or Cisco AnyConnect installed

The helper searches common Cisco installation paths automatically.

## Usage

Double-click:

`Start TU VPN Helper.bat`

Then fill in:

- VPN address
- TUB username
- TUB password
- Whether to save the password for the current Windows user

Click `Connect VPN`.

When Cisco reaches the 2FA page, enter the dynamic code manually.

## Calibration

Cisco windows can appear in slightly different sizes or positions, especially across monitors and display scaling settings. The helper stores calibration points as relative positions inside the Cisco window, not absolute screen coordinates.

For the Cisco gateway window:

- `Set VPN Box`: point to the center of the VPN address field
- `Set Connect`: point to the center of the Connect button

For the Cisco web login page:

- `Set Login User`: point to the center of the username field
- `Set Login Pass`: point to the center of the password field
- `Set Login Btn`: point to the center of the Login button

After clicking a calibration button, move the mouse to the requested target and wait 5 seconds.

## Local Configuration

Runtime configuration is stored locally at:

`%APPDATA%\TU Berlin VPN Helper\config.json`

This file is intentionally ignored by Git. Do not publish it.

If you share your computer, use `Clear` to remove the saved password.

## Security Notes

Saved passwords are encrypted with Windows user-level protection through PowerShell secure string conversion. This is convenient, but it is still a local saved password. Anyone using the same Windows account may be able to start the VPN flow if the password is saved.

For shared computers, prefer not saving the password.

Users are responsible for making sure this helper is allowed by their university, employer, or network administrator.
