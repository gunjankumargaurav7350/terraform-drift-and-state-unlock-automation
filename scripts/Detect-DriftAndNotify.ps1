<#
.SYNOPSIS
    Runs Terraform drift detection and sends Email / Teams notifications if drift is detected.
#>
[CmdletBinding()]
param(
    [string]$WorkingDir = "./terraform",
    [string]$TeamsWebhookUrl = $env:TEAMS_WEBHOOK_URL,
    [string]$SmtpServer = $env:SMTP_SERVER,
    [int]$SmtpPort = 587,
    [string]$SmtpUser = $env:SMTP_USER,
    [string]$SmtpPassword = $env:SMTP_PASSWORD,
    [string]$NotifyEmailTo = $env:NOTIFY_EMAIL_TO,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Send-TeamsAlert {
    param([string]$WebhookUrl, [string]$Title, [string]$SummaryText, [string]$ThemeColor)
    if ([string]::IsNullOrWhiteSpace($WebhookUrl)) {
        Write-Host "[INFO] TEAMS_WEBHOOK_URL not set; skipping Teams alert."
        return
    }
    $payload = @{
        "@type"      = "MessageCard"
        "@context"   = "http://schema.org/extensions"
        "themeColor" = $ThemeColor
        "summary"    = $Title
        "sections"   = @(
            @{
                "activityTitle" = $Title
                "text"          = $SummaryText
            }
        )
    } | ConvertTo-Json -Depth 5
    Invoke-RestMethod -Uri $WebhookUrl -Method Post -Body $payload -ContentType "application/json" | Out-Null
}

function Send-EmailAlert {
    param([string]$Server, [int]$Port, [string]$User, [string]$Password, [string]$To, [string]$Subject, [string]$HtmlBody)
    if ([string]::IsNullOrWhiteSpace($Server) -or [string]::IsNullOrWhiteSpace($To)) {
        Write-Host "[INFO] SMTP_SERVER or NOTIFY_EMAIL_TO not set; skipping email notification."
        return
    }
    $msg = New-Object System.Net.Mail.MailMessage
    $msg.From = if ($User) { $User } else { "terraform-drift@automation.local" }
    $msg.To.Add($To)
    $msg.Subject = $Subject
    $msg.IsBodyHtml = $true
    $msg.Body = $HtmlBody

    $client = New-Object System.Net.Mail.SmtpClient($Server, $Port)
    $client.EnableSsl = $true
    if ($User -and $Password) {
        $client.Credentials = New-Object System.Net.NetworkCredential($User, $Password)
    }
    $client.Send($msg)
}

if ($DryRun) {
    Write-Host "[DRY-RUN] Validating Terraform drift workflow in $WorkingDir"
    terraform -chdir="$WorkingDir" fmt -check -recursive
    terraform -chdir="$WorkingDir" init -backend=false
    terraform -chdir="$WorkingDir" validate
    Write-Host "[DRY-RUN] Validation succeeded. Drift exit code simulation: 0 (no drift)."
    exit 0
}

Write-Host "[INFO] Running terraform plan -detailed-exitcode in $WorkingDir"
$planOutput = terraform -chdir="$WorkingDir" plan -detailed-exitcode -input=false -no-color 2>&1
$exitCode = $LASTEXITCODE
$planText = ($planOutput | Out-String)

if ($exitCode -eq 0) {
    Write-Host "[OK] No infrastructure drift detected."
    exit 0
}
elseif ($exitCode -eq 2) {
    Write-Warning "[DRIFT DETECTED] Infrastructure differs from Terraform state!"
    $summaryLines = ($planText -split "?
" | Where-Object { $_ -match "Plan:|will be|must be replaced" }) -join "`n"
    $html = "<h2>Terraform Infrastructure Drift Detected</h2><p><strong>Directory:</strong> $WorkingDir</p><pre>$summaryLines</pre>"
    Send-TeamsAlert -WebhookUrl $TeamsWebhookUrl -Title "Terraform Drift Detected" -SummaryText $summaryLines -ThemeColor "FFA500"
    Send-EmailAlert -Server $SmtpServer -Port $SmtpPort -User $SmtpUser -Password $SmtpPassword -To $NotifyEmailTo -Subject "[ALERT] Terraform Drift Detected ($WorkingDir)" -HtmlBody $html
    exit 2
}
else {
    Write-Error "[ERROR] Terraform plan failed with exit code $exitCode.`n$planText"
    Send-TeamsAlert -WebhookUrl $TeamsWebhookUrl -Title "Terraform Drift Check Failed" -SummaryText $planText -ThemeColor "DC2626"
    exit $exitCode
}
