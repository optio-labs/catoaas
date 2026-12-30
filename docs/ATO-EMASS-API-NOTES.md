
what is the file format requirement for cATO nist sp 800 137 to read into eMASS and STIG VIEWER?

For continuous monitoring (cATO) under NIST SP 800-137, .ckl (XML) and .cklb (JSON) are the two standard checklist file formats that can be read directly into both eMASS and DISA STIG Viewer.

Supported File Formats


File Format	Underlying Structure	STIG Viewer Compatibility	eMASS Compatibility
.ckl	XML	Native to STIG Viewer 2.x; supported via import/export in STIG Viewer 3.x.	Supported across all eMASS instances as a scan result import.
.cklb	JSON	Native default format for STIG Viewer 3.x.	Supported in current eMASS instances and via the eMASS API.


Key Details for Ingestion & Automation

• NIST SP 800-137 Context. NIST SP 800-137 establishes the Information Security Continuous Monitoring (ISCM) framework rather than mandating a specific proprietary file extension. In DoD RMF and cATO pipelines, automated compliance tools (such as Evaluate-STIG, OpenSCAP, or Ansible/Chef InSpec) output scan data into .ckl or .cklb so it maps cleanly to Control Correlation Identifiers (CCIs).
• SCAP / XCCDF Results. Automated scanning engines often generate raw XCCDF (.xml) results. You can import XCCDF results directly into STIG Viewer 3.x to populate a checklist, and then save/export that checklist as a .ckl or .cklb for eMASS ingestion. (For more details on checklist importing, refer to the STIG Viewer 3.x User Guide.)
• Other eMASS Ingestion Formats. If you are pushing continuous monitoring data into eMASS outside of standard STIG checklists, eMASS also ingests .nessus files (for ACAS vulnerability scans), ARF / ASR (Asset Reporting Format / Asset Summary Report) XML files from automated compliance suites, and structured Excel (.xlsx) templates for bulk Test Result (TR) and POA&M updates.

Practical Tip for cATO Pipelines

• Prefer .cklb for modern automation. Because .cklb is JSON-based, it is much easier for CI/CD pipelines and scripts to parse, validate, and update programmatically without breaking XML schemas.
• Verify host metadata. Before importing .ckl or .cklb files into eMASS, ensure the asset's hostname, IP, or MAC address inside the file matches an existing asset record in your eMASS system; otherwise, eMASS will parse the file without rolling the findings up to your security controls.
If you tell me:
• Which automated scanning tools you are using (e.g., ACAS, Evaluate-STIG, OpenSCAP)
• Whether you are uploading via the eMASS UI or the eMASS API
I can help you map out the exact conversion or ingestion workflow.
AI responses may include mistakes. 
+4
• 
Cyber.mil
STIG Viewer 3.x User Guide
Feb 11, 2025 — DISA STIG Viewer 3.x (V1R5, 11 Feb 2025): Replaces STIG Viewer 2.x and STIG-SRG Applicability Guide for DOD. Features: XCCDF/ZIP S...
• 
rmfinsider.com
Import STIG Checklists into eMASS | RMF Insider
Oct 28, 2026 — # How to Import STIG Checklists into eMASS: .ckl, .cklb, and the Findings That Disappear The two formats, and which one your insta...
• 
Cyber.mil
SRG and STIG Tools | Cyber Exchange
# STIG Viewing Tools * The DOD/DISA STIG Viewer tool provides the capability to view one or more XCCDF (Extensible Configuration C...
Show all
        
       
eMASS API

When automating cATO pipelines via the eMASS API, scan and checklist files are ingested through the POST /api/systems/{systemId}/device-scan-results endpoint, which natively supports both .ckl and .cklb files.

1. Supported API Scan Formats

The device-scan-results endpoint categorizes .ckl and .cklb together under a single scan type (DISA STIG Viewer: CKL/CKLB). Alongside STIG checklists, the endpoint accepts:
• DISA STIG Viewer. .ckl (XML), .cklb (JSON), and .cmrs (CMRS XML)
• ACAS. .nessus and .asr/.arf (submitted together as a .zip containing a single scan pair)
• SCAP / Policy. SCAP Compliance Checker (SCC) and Policy Auditor outputs

2. Core API Ingestion Endpoints

Depending on how your cATO pipeline translates scan data into compliance records, you will typically interact with one of three endpoints:
• POST /api/systems/{systemId}/device-scan-results — Uploads raw scan files (.ckl, .cklb, .nessus) to the Assets module. Files must be uploaded consecutively (one scan result per request) rather than in bulk.
• POST /api/systems/{systemId}/test-results — Pushes structured JSON payloads directly to Assessment Procedures (APs) if your pipeline parses checklists and maps CCI results externally before calling eMASS.
• POST /api/systems/{systemId}/container-scan-results & /cloud-resource-results — Dedicated endpoints for cloud-native and containerized cATO pipelines (e.g., Twistlock/Prisma or cloud posture exports).

3. Authentication & Header Requirements

Every programmatic request to the eMASS API requires specific identity headers and certificates:
• PKI Client Certificate. Mutual TLS authentication using a trusted DoD/agency PKI certificate.
• api-key Header. Obtained by registering your client application via POST /api/api-key.
• user-uid Header. Required on POST, PUT, and DELETE requests when your API client is configured to act on behalf of a user (for DoD instances, this is the user's 10-digit DoD ID / EDIPI).

4. Automation Tooling & Implementation Tips

• Use .cklb over .ckl for API workflows. Because .cklb is native JSON, your pipeline can dynamically inject asset metadata (TARGET_DATA block: hostname, IP, MAC, FQDN) and update rule statuses before posting to the API without risking XML parsing errors.
• Pre-register assets via API. Before uploading .ckl/.cklb files, ensure the target host exists in your eMASS Hardware Baseline (PUT /api/systems/{systemId}/hw-baseline). If the target metadata inside the checklist does not match an existing asset, eMASS will ingest the file without linking findings to your controls.
• Leverage MITRE eMASSer. If you don't want to write raw API wrappers from scratch, MITRE maintains eMASSer (part of the SAF CLI), an open-source CLI and Ruby/Python-compatible client built specifically to automate device-scan-results uploads and test result updates in cATO pipelines.
If you let me know:
• Which scripting language or CI/CD tool you are building your pipeline in (e.g., Python, PowerShell, GitLab CI)
• Whether you need to map scan results directly to Assessment Procedures (APs) and POA&Ms automatically
I can share a sample request structure or pipeline pattern for your setup.
AI responses may include mistakes. Learn more
+1
• 
GitHub
emass_client/docs/eMASSGettingStarted.md at main - GitHub
REGISTER EXTERNAL APPLICATION. Authentication requires a PKI-valid/trusted client certificate and an API key. To obtain an API key...
• 
GitHub
eMASSer CLI Features - Open Source at MITRE
Current scan types that are supported: DISA STIG Viewer: CKL/CKLB; The CLI accepts multiple files, adds them to a zip archive and ...
• 
rmfinsider.com
Import STIG Checklists into eMASS | RMF Insider
Oct 28, 2026 — CKLB can be imported into eMASS, and the eMASS API exposes the pair under a single scan type for DISA STIG Viewer CKL and CKLB fil...
Show all

is there a open source api for emass for sandbox testing

Yes—while DISA does not provide an open-source version of the full eMASS backend application, MITRE maintains an open-source eMASS OpenAPI specification (eMASSRestOpenApi.yaml) along with pre-configured mock servers that let you test API calls, .ckl/.cklb uploads, and client wrappers in a sandbox without needing PKI certificates or a live DoD instance.

1. Hosted Interactive Mock Server (Zero Setup)

MITRE hosts a public Stoplight Prism mock server directly inside their API documentation:
• Interactive UI & Docs. Browse and test endpoints directly via the MITRE eMASS API ReDoc Viewer.
• Mock Base URL. Point your test scripts to https://stoplight.io/mocks/mitre/emasser/32836028/api.
• Sandbox Headers. The mock server accepts any dummy string (such as 123) for api-key and user-uid. You can also pass a Prefer header (code=200 for static responses or code=200, dynamic=true for randomized schema-valid responses).

2. Local Docker / CLI Mock Server (Offline Sandbox)

If you want to run a sandbox inside your local environment or CI/CD pipeline, you can spin up your own mock server using the open-source OpenAPI spec from the MITRE emass_client GitHub repository:
• Run via Stoplight Prism CLI. Install @stoplight/prism-cli (or use Docker) and point it at docs/eMASSRestOpenApi.yaml from the repository to serve a local mock API at http://localhost:4010/api.
• Alternative Open-Source Mock Engines. Because MITRE publishes a standard OpenAPI v3 YAML file (eMASSRestOpenApi.yaml), you can also load it into tools like Microcks or Mockoon if you want stateful or custom rule-based responses in your sandbox.

3. Open-Source Client SDKs & CLI

To avoid writing HTTP boilerplate while testing against the sandbox, MITRE also auto-generates open-source clients from the same specification:
• Language SDKs. Ready-to-use client libraries in Python, TypeScript, Ruby, and Go via mitre/emass_client.
• CLI Wrapper. The MITRE eMASSer CLI (also available as a Docker image mitre/emasser:latest) lets you test commands like saf emasser post device_scan directly against your localhost mock URL.
Note on Sandbox Limitations: Because these sandboxes are OpenAPI schema mocks rather than a stateful database, they will validate your request structure, headers, and file payloads and return realistic 200/400/500 JSON responses, but they will not actually parse the contents of your .ckl/.cklb file or persist new POA&Ms across calls.
If you let me know:
• Whether you prefer a local Docker setup or Python/TypeScript SDK integration
• Which specific endpoints you want to mock first (e.g., device-scan-results, test-results, or poams)
I can share the exact commands or starter snippet to spin up your sandbox.
AI responses may include mistakes. Learn more
+3
• 
GitHub
GitHub - mitre/emass_client: The eMASS client repository maintains ...
The eMASS API specification provides a broad understanding of how the API behaves and how the API links with eMASS application ins...
• 
GitHub
Enterprise Mission Assurance Support Service (eMASS)
# Enterprise Mission Assurance Support Service (eMASS) * Authentication * Test getTest connection to the API * Registration postRe...
• 
GitHub
GitHub - mitre/emasser: eMASSer is a command-line interface (CLI ...
eMASSer is a command-line interface (CLI) that aims to automate routine business use-cases and provide utility surrounding the Ent...
Show all

i would rather write emass api from scratch using go, ruby is a bit antiquated. my project uses go

Writing a custom Go client from scratch is a great call for a cATO pipeline—Go's native crypto/tls and mime/multipart packages handle DoD PKI mutual TLS and .cklb/.ckl file uploads cleanly without external dependencies.

1. Local Sandbox Setup (Docker + Prism)

To test your Go client locally without hitting a live eMASS instance, spin up a mock server using MITRE's open-source OpenAPI specification (eMASSRestOpenApi.yaml):
bash
# 1. Clone the OpenAPI spec from MITRE's repository
git clone https://github.com

# 2. Run Stoplight Prism via Docker on port 4010
docker run --init --rm -p 4010:4010 \
  -v $(pwd)/emass_client/docs:/tmp \
  stoplight/prism:5 mock -h 0.0.0.0 /tmp/eMASSRestOpenApi.yaml
Use code with caution.
Your local sandbox will be live at http://localhost:4010/api and will strictly validate your request headers, query parameters, and multipart form payloads against the official eMASS v3.12+ schema.

2. Core Go Client Pattern (mTLS + Multipart .cklb Upload)

When writing your Go client, structure it around a reusable http.Client configured for mutual TLS (which you can toggle off when pointing at localhost:4010) and a multipart form builder for POST /api/systems/{systemId}/device-scan-results.
go
package main

import (
	"bytes"
	"crypto/tls"
	"crypto/x509"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"os"
	"path/filepath"
	"time"
)

type EMASSClient struct {
	BaseURL    string
	APIKey     string
	UserUID    string
	HTTPClient *http.Client
}

// NewEMASSClient initializes a client with optional mTLS for production eMASS
func NewEMASSClient(baseURL, apiKey, userUID, certFile, keyFile, caFile string) (*EMASSClient, error) {
	tlsConfig := &tls.Config{MinVersion: tls.VersionTLS12}

	if certFile != "" && keyFile != "" {
		cert, err := tls.LoadX509KeyPair(certFile, keyFile)
		if err != nil {
			return nil, fmt.Errorf("failed to load client cert: %w", err)
		}
		tlsConfig.Certificates = []tls.Certificate{cert}
	}

	if caFile != "" {
		caCert, err := os.ReadFile(caFile)
		if err != nil {
			return nil, fmt.Errorf("failed to read CA cert: %w", err)
		}
		caCertPool := x509.NewCertPool()
		caCertPool.AppendCertsFromPEM(caCert)
		tlsConfig.RootCAs = caCertPool
	}

	return &EMASSClient{
		BaseURL: baseURL,
		APIKey:  apiKey,
		UserUID: userUID,
		HTTPClient: &http.Client{
			Timeout:   60 * time.Second,
			Transport: &http.Transport{TLSClientConfig: tlsConfig},
		},
	}, nil
}

// UploadDeviceScan sends a .ckl or .cklb file to /api/systems/{systemId}/device-scan-results
func (c *EMASSClient) UploadDeviceScan(systemID int, filePath string, isBaseline bool) ([]byte, error) {
	file, err := os.Open(filePath)
	if err != nil {
		return nil, err
	}
	defer file.Close()

	body := &bytes.Buffer{}
	writer := multipart.NewWriter(body)

	// eMASS expects the file field to be named "filename"
	part, err := writer.CreateFormFile("filename", filepath.Base(filePath))
	if err != nil {
		return nil, err
	}
	if _, err := io.Copy(part, file); err != nil {
		return nil, err
	}

	if err := writer.Close(); err != nil {
		return nil, err
	}

	url := fmt.Sprintf("%s/systems/%d/device-scan-results?isBaseline=%t", c.BaseURL, systemID, isBaseline)
	req, err := http.NewRequest(http.MethodPost, url, body)
	if err != nil {
		return nil, err
	}

	// Required eMASS headers
	req.Header.Set("Content-Type", writer.FormDataContentType())
	req.Header.Set("Accept", "application/json")
	req.Header.Set("api-key", c.APIKey)
	req.Header.Set("user-uid", c.UserUID)

	resp, err := c.HTTPClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	respBody, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, err
	}

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return respBody, fmt.Errorf("eMASS API error (status %d): %s", resp.StatusCode, string(respBody))
	}

	return respBody, nil
}

func main() {
	// Point to local Prism sandbox (leave cert paths empty for local HTTP mock)
	client, err := NewEMASSClient("http://localhost:4010/api", "sandbox-key", "1234567890", "", "", "")
	if err != nil {
		panic(err)
	}

	resp, err := client.UploadDeviceScan(35, "./sample_checklist.cklb", false)
	if err != nil {
		fmt.Printf("Upload failed: %v\n", err)
		return
	}
	fmt.Printf("Response: %s\n", string(resp))
}
Use code with caution.

3. Go-Specific Tips for eMASS Integration

• Reference MITRE's generated Go types. Even if you want to write your own clean HTTP client from scratch, check the src/go directory in the MITRE emass_client GitHub repo or generate your own structs from eMASSRestOpenApi.yaml using oapi-codegen. That saves you from manually typing out dozens of nested JSON response structs (like meta, data, and errors envelopes).
• Watch the form field name. On device-scan-results, eMASS expects the multipart form field key to be filename (not file), and query parameter isBaseline (true/false) is required.
• Handle .cklb structs natively. Because .cklb is standard JSON, you can unmarshal your .cklb files directly into Go structs to verify or patch target_data (hostname/IP/FQDN) before streaming them into multipart.NewWriter.
If you'd like, I can help you with:
Go struct definitions for parsing and modifying .cklb JSON checklists prior to uploadWorkflow endpoints for registering assets (hw-baseline) or verifying scan ingestion status (workflow-instances) in Go

