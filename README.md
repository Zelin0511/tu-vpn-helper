# VPN and RDP Helper

A small Windows helper for Cisco Secure Client / AnyConnect VPN login and Remote Desktop startup.

It is designed for workflows where fixed VPN login details are repetitive, but the dynamic 2-factor authentication code must still be entered manually.

## What It Does

- Stores a VPN gateway address entered by the user
- Stores a VPN username
- Optionally stores the VPN password encrypted for the current Windows user
- Opens Cisco Secure Client
- Fills the VPN gateway address and clicks Connect
- Fills the Cisco web login username and password
- Leaves the dynamic 2FA code for the user to enter manually
- Lets users calibrate click positions for different displays, scaling, and Cisco window layouts
- Opens a Windows Remote Desktop session after VPN login

## What It Does Not Do

- It does not bypass 2FA.
- It does not generate or store dynamic authentication codes.
- It does not send credentials to any server except the local Cisco Secure Client and Windows Remote Desktop login flows.
- It does not include any user credentials, organization-specific addresses, or local configuration in this repository.

## Requirements

- Windows
- PowerShell
- Cisco Secure Client or Cisco AnyConnect installed
- Windows Remote Desktop Client (`mstsc.exe`) for the RDP feature

The helper searches common Cisco installation paths automatically.

## Usage

Double-click:

`Start VPN and RDP Helper.bat`

Then fill in:

- VPN address
- VPN username
- VPN password
- Whether to save the VPN password for the current Windows user

Click `Connect VPN`.

When Cisco reaches the 2FA page, enter the dynamic code manually.

To open a remote desktop session, fill in:

- RDP server
- RDP username

Then click `Open RDP`.

The helper opens Windows Remote Desktop with the server and username prefilled. The remote desktop password is handled by the Windows Remote Desktop credential prompt.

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

`%APPDATA%\VPN and RDP Helper\config.json`

This file is intentionally ignored by Git. Do not publish it.

If you share your computer, use `Clear` to remove the saved VPN password.

## Security Notes

Saved VPN passwords are encrypted with Windows user-level protection through PowerShell secure string conversion. This is convenient, but it is still a local saved password. Anyone using the same Windows account may be able to start the VPN flow if the password is saved.

For shared computers, prefer not saving the VPN password.

Users are responsible for making sure this helper is allowed by their university, employer, or network administrator.
