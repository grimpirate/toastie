# ==============================================================================
# Windows Toast Notification Helpers (Windows PowerShell 5.1)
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

    if ($PSBoundParameters.ContainsKey('ScheduledTime')) {
        if ($ScheduledTime -le (Get-Date)) {
            Write-Warning "ScheduledTime must be in the future. Showing notification immediately instead."
            $Toast = [Windows.UI.Notifications.ToastNotification]::new($XmlDoc)
            $Notifier.Show($Toast)
        }
        else {
            $DeliveryTime = [DateTimeOffset]$ScheduledTime
            $ScheduledToast = [Windows.UI.Notifications.ScheduledToastNotification]::new($XmlDoc, $DeliveryTime)
            $ScheduledToast.Id = [Guid]::NewGuid().ToString("N").Substring(0, 15)
            $Notifier.AddToSchedule($ScheduledToast)
            Write-Output "Notification scheduled for $($ScheduledTime.ToString('g'))."
        }
    }
    else {
        $Toast = [Windows.UI.Notifications.ToastNotification]::new($XmlDoc)
        $Notifier.Show($Toast)
    }
}

function Get-ScheduledToastNotification {
    [CmdletBinding()]
    param ()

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
            RawObject    = $Item
        }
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
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        $AppId = 'PowerShell.ToastReminder'
        $Notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppId)
    }

    process {
        $ScheduledList = $Notifier.GetScheduledToastNotifications()

        if (-not $All -and [string]::IsNullOrWhiteSpace($Title)) {
            Write-Warning "Specify a -Title (supports wildcards) or use -All to clear everything."
            return
        }

        foreach ($Item in $ScheduledList) {
            $TextNodes = $Item.Content.GetElementsByTagName("text")
            $ItemTitle = if ($TextNodes.Count -gt 0) { $TextNodes[0].InnerText } else { "" }

            if ($All -or ($ItemTitle -like $Title)) {
                if ($PSCmdlet.ShouldProcess("'$ItemTitle' scheduled for $($Item.DeliveryTime.LocalDateTime)", "Cancel Notification")) {
                    $Notifier.RemoveFromSchedule($Item)
                    Write-Output "Cancelled: '$ItemTitle'"
                }
            }
        }
    }
}
