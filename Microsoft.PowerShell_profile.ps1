# ==============================================================================
# Cross-Compatible Windows Toast Notification Helpers (PowerShell 5.1 & 7+)
# ==============================================================================

function Show-ToastNotification {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Title,

        [Parameter(Mandatory = $true, Position = 1)]
        [string]$Message,

        [Parameter(Mandatory = $false)]
        [datetime]$ScheduledTime,

        [Parameter(Mandatory = $false)]
        [switch]$EnableSnooze,

        [Parameter(Mandatory = $false)]
        [switch]$Silent
    )

    $HasSchedule = $PSBoundParameters.ContainsKey('ScheduledTime')
    $SchedString = if ($HasSchedule) { $ScheduledTime.ToString("o") } else { "" }

    $CoreLogic = {
        param($Title, $Message, $HasSchedule, $SchedString, $EnableSnooze, $Silent)

        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null

        $SafeTitle = [System.Security.SecurityElement]::Escape($Title)
        $SafeMessage = [System.Security.SecurityElement]::Escape($Message)

        $ScenarioAttr = if ($EnableSnooze) { 'scenario="reminder"' } else { '' }
        $AudioXml = if ($Silent) { '<audio silent="true" />' } else { '' }

        $ActionsXml = if ($EnableSnooze) {
            @"
    <actions>
        <input id="snoozeTime" type="selection" defaultInput="5">
            <selection id="5" content="5 minutes" />
            <selection id="15" content="15 minutes" />
            <selection id="60" content="1 hour" />
        </input>
        <action activationType="system" arguments="snooze" hint-inputId="snoozeTime" content="" />
        <action activationType="system" arguments="dismiss" content="" />
    </actions>
"@
        } else { '' }

        $ToastXmlString = @"
<toast $ScenarioAttr>
    <visual>
        <binding template="ToastGeneric">
            <text>$SafeTitle</text>
            <text>$SafeMessage</text>
        </binding>
    </visual>
    $ActionsXml
    $AudioXml
</toast>
"@

        $XmlDoc = New-Object Windows.Data.Xml.Dom.XmlDocument
        $XmlDoc.LoadXml($ToastXmlString)

        $AppId = 'PowerShell.ToastReminder'
        $Notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppId)

        if ($HasSchedule) {
            $TargetTime = [datetime]::Parse($SchedString)
            if ($TargetTime -le (Get-Date)) {
                Write-Warning "ScheduledTime must be in the future. Showing notification immediately instead."
                $Toast = [Windows.UI.Notifications.ToastNotification]::new($XmlDoc)
                $Notifier.Show($Toast)
            }
            else {
                $DeliveryTime = [DateTimeOffset]$TargetTime
                $ScheduledToast = [Windows.UI.Notifications.ScheduledToastNotification]::new($XmlDoc, $DeliveryTime)
                $ScheduledToast.Id = [Guid]::NewGuid().ToString("N").Substring(0, 15)
                $Notifier.AddToSchedule($ScheduledToast)
                Write-Output "Notification scheduled for $($TargetTime.ToString('g'))."
            }
        }
        else {
            $Toast = [Windows.UI.Notifications.ToastNotification]::new($XmlDoc)
            $Notifier.Show($Toast)
        }
    }

    if ($PSVersionTable.PSVersion.Major -ge 6) {
        powershell.exe -NoProfile -NonInteractive -Command $CoreLogic -Args $Title, $Message, $HasSchedule, $SchedString, ([bool]$EnableSnooze), ([bool]$Silent)
    }
    else {
        & $CoreLogic $Title $Message $HasSchedule $SchedString ([bool]$EnableSnooze) ([bool]$Silent)
    }
}

function Get-ScheduledToastNotification {
    [CmdletBinding()]
    param ()

    $CoreLogic = {
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null

        $AppId = 'PowerShell.ToastReminder'
        $Notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppId)
        $ScheduledList = $Notifier.GetScheduledToastNotifications()

        foreach ($Item in $ScheduledList) {
            $TextNodes = $Item.Content.GetElementsByTagName("text")
            [PSCustomObject]@{
                Id           = $Item.Id
                DeliveryTime = $Item.DeliveryTime.LocalDateTime
                Title        = if ($TextNodes.Count -gt 0) { $TextNodes[0].InnerText } else { "" }
                Message      = if ($TextNodes.Count -gt 1) { $TextNodes[1].InnerText } else { "" }
            }
        }
    }

    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $Json = powershell.exe -NoProfile -NonInteractive -Command {
            $Data = & ([scriptblock]::Create($args[0]))
            @($Data) | ConvertTo-Json -Compress
        } -Args $CoreLogic.ToString()

        if (-not [string]::IsNullOrWhiteSpace($Json)) {
            $Items = $Json | ConvertFrom-Json
            foreach ($Item in $Items) {
                $Item.DeliveryTime = [datetime]$Item.DeliveryTime
                $Item
            }
        }
    }
    else {
        & $CoreLogic
    }
}

function Remove-ScheduledToastNotification {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param (
        [Parameter(Mandatory = $false, Position = 0, ValueFromPipelineByPropertyName = $true)]
        [string]$Title,

        [Parameter(Mandatory = $false)]
        [switch]$All
    )

    begin {
        $ItemsToCancel = @()
        $CurrentList = @(Get-ScheduledToastNotification)
    }

    process {
        if (-not $All -and [string]::IsNullOrWhiteSpace($Title)) {
            Write-Warning "Specify a -Title (supports wildcards) or use -All to clear everything."
            return
        }

        foreach ($Item in $CurrentList) {
            if ($All -or ($Item.Title -like $Title)) {
                if ($PSCmdlet.ShouldProcess("'$($Item.Title)' scheduled for $($Item.DeliveryTime)", "Cancel Notification")) {
                    $ItemsToCancel += $Item.Id
                }
            }
        }
    }

    end {
        if ($ItemsToCancel.Count -eq 0) { return }

        $CoreRemove = {
            param($Ids)
            [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
            $AppId = 'PowerShell.ToastReminder'
            $Notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppId)

            foreach ($Scheduled in $Notifier.GetScheduledToastNotifications()) {
                if ($Ids -contains $Scheduled.Id) {
                    $TextNodes = $Scheduled.Content.GetElementsByTagName("text")
                    $ItemTitle = if ($TextNodes.Count -gt 0) { $TextNodes[0].InnerText } else { "" }
                    $Notifier.RemoveFromSchedule($Scheduled)
                    Write-Output "Cancelled: '$ItemTitle'"
                }
            }
        }

        if ($PSVersionTable.PSVersion.Major -ge 6) {
            $IdCsv = $ItemsToCancel -join ","
            powershell.exe -NoProfile -NonInteractive -Command {
                param($ScriptStr, $Csv)
                $IdArray = $Csv -split ","
                & ([scriptblock]::Create($ScriptStr)) $IdArray
            } -Args $CoreRemove.ToString(), $IdCsv
        }
        else {
            & $CoreRemove $ItemsToCancel
        }
    }
}
