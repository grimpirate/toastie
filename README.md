Windows PowerShell Scheduled Toast Notification

# Setup
Copy Microsoft.PowerShell_profile.ps1 to Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1 or run the following to create the file
```
if (!(Test-Path -Path $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force }
```
Run Microsoft.PowerShell_profile.ps1 to load these functions into your shell sessions permanently
```
. Microsoft.PowerShell_profile.ps1
```
If running scripts is disabled
```
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```
Register a Custom App ID "Powershell Reminder"
Only run this code ONCE
```
. Register.PowerShell.ToastReminder.ps1
```

# PowerShell Toast Notification Command Reference

## 1. `Show-ToastNotification`
Displays a notification immediately or queues it in Windows for a future date and time.

* **Basic immediate notification (using named parameters):**
  ```powershell
  Show-ToastNotification -Title "Backup Complete" -Message "All files synced to the server."
  ```

* **Positional shorthand (omitting `-Title` and `-Message`):**
  ```powershell
  Show-ToastNotification "Build Finished" "0 errors found."
  ```

* **Silent notification (no Windows chime):**
  ```powershell
  Show-ToastNotification -Title "Sync Update" -Message "Background sync finished." -Silent
  ```

* **Persistent reminder with Snooze/Dismiss buttons (stays on screen until clicked):**
  ```powershell
  Show-ToastNotification -Title "Daily Standup" -Message "Meeting starts now." -EnableSnooze
  ```

* **Schedule for a specific date and time:**
  ```powershell
  Show-ToastNotification -Title "Submit Report" -Message "Due by 5:00 PM." -ScheduledTime "2026-12-01 16:45:00"
  ```

* **Schedule relative to right now (e.g., 30 minutes or 4 hours ahead):**
  ```powershell
  Show-ToastNotification -Title "Take a Break" -Message "Step away from the screen." -ScheduledTime (Get-Date).AddMinutes(30)
  ```

* **Combine all options (Scheduled + Snooze/Dismiss + Silent):**
  ```powershell
  Show-ToastNotification "Medication" "Evening dose." -ScheduledTime (Get-Date).AddHours(4) -EnableSnooze -Silent
  ```

---

## 2. `Get-ScheduledToastNotification`
Retrieves all pending notifications currently queued in Windows for your PowerShell app ID.

* **List all queued reminders (raw object output):**
  ```powershell
  Get-ScheduledToastNotification
  ```

* **Display as a clean, readable table:**
  ```powershell
  Get-ScheduledToastNotification | Format-Table DeliveryTime, Title, Message -AutoSize
  ```

* **Filter for reminders scheduled today:**
  ```powershell
  Get-ScheduledToastNotification | Where-Object { \$_.DeliveryTime.Date -eq (Get-Date).Date }
  ```

* **Count how many reminders are currently scheduled:**
  ```powershell
  @(Get-ScheduledToastNotification).Count
  ```

---

## 3. `Remove-ScheduledToastNotification`
Cancels queued notifications before they fire.

* **Cancel by exact title:**
  ```powershell
  Remove-ScheduledToastNotification -Title "Submit Report"
  ```

* **Cancel by partial title using `*` wildcards (positional shorthand):**
  ```powershell
  Remove-ScheduledToastNotification "*Meeting*"
  ```

* **Preview what would be cancelled without actually deleting (`-WhatIf`):**
  ```powershell
  Remove-ScheduledToastNotification -Title "*Report*" -WhatIf
  ```

* **Ask for confirmation before deleting each match (`-Confirm`):**
  ```powershell
  Remove-ScheduledToastNotification -Title "*Break*" -Confirm
  ```

* **Cancel every scheduled notification at once (`-All`):**
  ```powershell
  Remove-ScheduledToastNotification -All
  ```

* **Interactive pipeline selection (select rows in a pop-up window and click OK to cancel them):**
  ```powershell
  Get-ScheduledToastNotification | Out-GridView -PassThru | Remove-ScheduledToastNotification
  ```
