<#
.SYNOPSIS
    Safely breaks stale Azure Blob leases / Terraform state locks and sends an audit notification.
#>
[CmdletBinding()]
param(
    [string]$WorkingDir = "./terraform",
    [string]$LockId = "",
    [string]$StorageAccountName = $env:TF_STATE_STORAGE_ACCOUNT,
    [string]$ContainerName = "tfstate",
    [string]$BlobName = $env:TF_STATE_BLOB_NAME,
    [string]$TeamsWebhookUrl = $env:TEAMS_WEBHOOK_URL,
    [switch]$BreakBlobLease,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($DryRun) {
    Write-Host "[DRY-RUN] Would inspect state lock in '$WorkingDir' (LockId='$LockId', BreakBlobLease=$BreakBlobLease)."
    exit 0
}

if ($BreakBlobLease -and $StorageAccountName -and $BlobName) {
    Write-Host "[INFO] Checking Azure Blob lease status for $StorageAccountName/$ContainerName/$BlobName..."
    $leaseStatus = az storage blob show --account-name $StorageAccountName --container-name $ContainerName --name $BlobName --auth-mode login --query "properties.lease.status" -o tsv
    if ($leaseStatus -eq "locked") {
        Write-Warning "[ACTION] Breaking locked Azure Blob lease on $BlobName..."
        az storage blob lease break --account-name $StorageAccountName --container-name $ContainerName --blob-name $BlobName --auth-mode login | Out-Null
        Write-Host "[OK] Blob lease broken."
    }
    else {
        Write-Host "[INFO] Blob lease status is '$leaseStatus' (not locked)."
    }
}

if (-not [string]::IsNullOrWhiteSpace($LockId)) {
    Write-Host "[ACTION] Running terraform force-unlock -force $LockId"
    terraform -chdir="$WorkingDir" force-unlock -force $LockId
    Write-Host "[OK] Terraform state lock $LockId released."
}

if (-not [string]::IsNullOrWhiteSpace($TeamsWebhookUrl)) {
    $payload = @{
        "@type"      = "MessageCard"
        "themeColor" = "0078D4"
        "summary"    = "Terraform State Unlocked"
        "text"       = "State unlock executed for **$WorkingDir** (LockId: `$LockId`, BreakBlobLease: $BreakBlobLease)."
    } | ConvertTo-Json
    Invoke-RestMethod -Uri $TeamsWebhookUrl -Method Post -Body $payload -ContentType "application/json" | Out-Null
}
