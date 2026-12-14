# OWASP & Open-Source DevSecOps Security Controls

This repository implements open-source SAST, SCA, IaC, Container, Supply-Chain, and Secret detection gates aligned with the **[OWASP DevSecOps Guideline](https://github.com/OWASP/DevSecOpsGuideline)**, **[OWASP Reusable Security Pipelines](https://github.com/OWASP/Reusable-Security-Pipelines)**, **[OWASP Top 10](https://github.com/OWASP/Top10)**, and **[OWASP Cheat Sheet Series](https://github.com/OWASP/CheatSheetSeries)**.

## Security Toolchain Matrix

| Security Layer | Open-Source Tool | OWASP Alignment | Output / Gate |
| :--- | :--- | :--- | :--- |
| **Secret Detection** | **Gitleaks** + **TruffleHog** | OWASP A02 / A07 (Cryptographic & Auth Failures) | `gitleaks.sarif` + verified secret check |
| **SAST (Code & IaC Patterns)** | **Semgrep** (`p/owasp-top-ten`, `p/terraform`, `p/secrets`, `p/dockerfile`) | OWASP Reusable Security Pipelines (SAST) | `owasp-sast-semgrep.sarif` |
| **IaC Misconfiguration** | **Checkov** + **tfsec** + **Trivy Config** + **Checkmarx KICS** + **TFLint** | OWASP A05 (Security Misconfiguration) | `checkov.sarif`, `tfsec.sarif`, `trivy-iac.sarif`, `kics.sarif` |
| **Supply Chain & SBOM** | **OWASP CycloneDX** (via Trivy FS) + **Google OSV-Scanner** + **OWASP Dependency-Check** | OWASP A06 (Vulnerable & Outdated Components) | `owasp-sbom.cdx.json`, `osv-scanner.sarif`, `trivy-sca.sarif` |
| **Container & K8s Security** | **Hadolint** + **Trivy K8s/Config** | OWASP Docker & Kubernetes Top 10 | `hadolint.sarif`, `trivy-iac.sarif` |
| **Pipeline Hardening** | Pinned Action versions, least-privilege `GITHUB_TOKEN`, secretless Azure OIDC/Key Vault patterns | OWASP CI/CD Top 10 | GitHub Actions artifacts (`owasp-security-reports`) |

## Workflows
- GitHub Actions: [`.github/workflows/owasp-devsecops-security.yml`](../.github/workflows/owasp-devsecops-security.yml)
- Azure DevOps Pipelines: [`azure-pipelines.yml`](../azure-pipelines.yml)
