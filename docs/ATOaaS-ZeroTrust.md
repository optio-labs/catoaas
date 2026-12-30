OpenBao is a secrets management tool, whereas Keycloak is an Identity and Access Management (IAM) system. Rather than competing, they solve different security problems and are frequently used together.

Core Purpose

• OpenBao (Secrets Manager). Designed to securely store, manage, and distribute sensitive infrastructure data like API keys, passwords, TLS certificates, and encryption keys. It is an open-source fork of HashiCorp Vault.
• Keycloak (Identity & Access Management). Designed to handle user authentication and authorization. It manages user accounts, logins, Single Sign-On (SSO), Multi-Factor Authentication (MFA), and role-based access across applications.

Side-by-Side Comparison


Feature	OpenBao	Keycloak
Primary Focus	Machine & infrastructure secrets	Human users & application logins
What It Stores	API keys, database credentials, encryption keys, certificates	User profiles, passwords, roles, group memberships
Key Protocols/Features	Dynamic secrets, encryption-as-a-service, key rotation, leasing	OAuth 2.0, OpenID Connect (OIDC), SAML, SSO, MFA
Typical Users	Applications, microservices, CI/CD pipelines, DevOps engineers	End-users, employees, web/mobile applications

Side-by-Side ComparisonExport to Sheets

How They Work Together

In a modern software stack, these two tools complement each other:
• Keycloak acts as the identity provider (IdP) that verifies who a user is.
• OpenBao can be configured to trust Keycloak via OpenID Connect (OIDC). An engineer logs into Keycloak (using SSO and MFA), and OpenBao uses that verified identity to grant temporary access to specific secrets or database credentials.
Are you trying to:
• Choose a tool for a specific project or compliance requirement
• Connect OpenBao and Keycloak together using OIDC
Let me know your use case and I can walk you through the setup or architecture.
AI responses may include mistakes. Learn more
+2
• 
LinkedIn·Suyog Yadav
Keycloak and OpenBao in Banking Security Architecture
Day 2: Keycloak and OpenBao in Banking Security Architecture Securing Modern Banking Platforms with Keycloak and OpenBao Security ...
• 
OpenBao
OpenBao
OpenBao exists to maintain and improve a software solution to manage, store, and distribute sensitive data including secrets, cert...
• 
pilae.com
OpenBao SSO with Keycloak (OIDC) - Pilae
OpenBao SSO with Keycloak (OIDC) | Pilae - SSO and identityKeycloak or Entra ID, groups and MFA, across every app. - Keycloak - Op...
Show all
how does this fit in with redhat idm?
6:26 PM
Red Hat Identity Management (IdM) acts as the foundational system directory for Linux hosts and core user accounts, whereas Keycloak handles modern web Single Sign-On (SSO) and OpenBao manages application and infrastructure secrets.
In a complete enterprise stack, these three tools form a layered security chain rather than replacing one another.

The Three-Layer Architecture


Layer	Tool	Core Responsibility
1. Core Directory & OS Layer	Red Hat IdM (FreeIPA)	Stores the "source of truth" for user identities, groups, Linux host permissions (sudo, SSH), DNS, and Kerberos tickets.
2. Application SSO Layer	Keycloak (Red Hat build of Keycloak)	Connects to IdM to expose those user accounts to modern web/cloud apps via OIDC, OAuth 2.0, and SAML.
3. Secrets & Machine Layer	OpenBao	Stores dynamic database credentials, API keys, and certificates for microservices, CI/CD pipelines, and containers.

The Three-Layer ArchitectureExport to Sheets

How They Fit Together

• Red Hat IdM + Keycloak (User Federation). Red Hat IdM excels at authenticating Linux servers and managing internal infrastructure using LDAP and Kerberos, but it lacks native support for modern web protocols like OAuth 2.0 or SAML. You connect Keycloak to Red Hat IdM via LDAP or SSSD so users can log into modern web applications using their core IdM credentials. (Note: Modern RHEL versions also allow IdM to delegate authentication back to Keycloak if you want to enforce Keycloak's MFA on Linux logins).
• Keycloak + OpenBao (Human Access to Secrets). OpenBao does not need its own separate database of human users. Instead, you configure OpenBao to trust Keycloak via OIDC. When an engineer needs to view an API key or request a temporary database password from OpenBao, they authenticate through Keycloak—which checks their group permissions in Red Hat IdM.
• Red Hat IdM vs. OpenBao (Vaults & Certificates). Red Hat IdM includes a basic built-in feature called IdM Vaults and a Certificate Authority (CA). While IdM Vaults are fine for storing static passwords tied to Linux hosts or Kerberos principals, OpenBao is built for cloud-native workloads—offering dynamic, short-lived secrets, automated rotation, and deep integration with Kubernetes and OpenShift.

Typical Authentication Flow

1. A developer logs into Keycloak using their company username and password.
2. Keycloak verifies those credentials against Red Hat IdM in the background.
3. Keycloak issues an OIDC token to the developer containing their IdM group memberships (e.g., role: database-admin).
4. The developer presents that token to OpenBao, which maps their group role to a policy and generates a temporary database password that expires in one hour.
To help tailor this to your environment, let me know:
• Are you already running Red Hat IdM and looking to modernize your stack?
• What is your target platform (bare-metal RHEL servers, OpenShift/Kubernetes, or a hybrid mix)?
I can outline the specific integration steps or highlight potential pitfalls for your setup.
AI responses may include mistakes. Learn more
+8
• 
Red Hat
Integrating identity management with single sign-on for Red Hat ...
Integrating identity management with single sign-on for Red Hat solutions. Enter the name of the realm to be IdM and leave it enab...
• 
Red Hat Documentation
Chapter 115. Using external identity providers to authenticate to IdM
This example associates the external IdP reference keycloak-server1. Your IdM client and IdM servers are using RHEL 8.7 or later. ...
• 
Red Hat Documentation
Chapter 1. Red Hat build of Keycloak features and concepts
Lightweight Directory Access Protocol (LDAP) and Active Directory SSSD and FreeIPA Identity Management integration FreeIPA/IdM ser...
Show all

Red Hat IdM excels at authenticating Linux servers and managing internal infrastructure using LDAP and Kerberos, but it lacks native support for modern web protocols like OAuth 2.0 or SAML.  How do i support OAuth2

To support OAuth 2.0 (and OpenID Connect) with Red Hat IdM, deploy Keycloak as a protocol bridge in front of IdM.
Red Hat IdM does not have a native OAuth 2.0 server. Instead, you connect Keycloak to IdM's backend directory so Keycloak can issue OAuth 2.0 tokens on behalf of your IdM users.

Step 1: Choose Your Connection Method

You have two ways to link Keycloak to Red Hat IdM, depending on where Keycloak is hosted:
• LDAP User Federation (Recommended for Containers/Cloud). Connect Keycloak directly to IdM's 389 Directory Server over LDAPS (ldaps://https://example.com). This works anywhere—including OpenShift, Kubernetes, or Docker—without needing the Keycloak host to be joined to the IdM domain.
• SSSD Federation (Best for RHEL VMs). Install Keycloak directly on a RHEL server that is enrolled as an IdM client. Keycloak communicates locally with the System Security Services Daemon (SSSD) over D-Bus. This automatically handles group lookups and allows seamless Kerberos desktop SSO (SPNEGO) so domain-joined users don't even have to type a password.

Step 2: Configure Keycloak as the OAuth 2.0 Provider

Once Keycloak is synced with IdM, you expose OAuth 2.0 to your applications:
1. Create a Realm. Set up a dedicated realm in Keycloak (e.g., corp-realm) to isolate your corporate users and applications.
2. Configure User Federation. In the Keycloak Admin Console, go to User Federation, select LDAP (or SSSD), and point it to your IdM server using a read-only bind account. Map standard IdM attributes (uid for username, cn for groups).
3. Sync Users and Groups. Run a sync to pull your IdM accounts into Keycloak. Changes to passwords or group memberships in IdM will now automatically apply to Keycloak logins.
4. Register Your App as a Client. Go to Clients > Create client, select OpenID Connect (which runs on top of OAuth 2.0), and enter your application's redirect URIs. Keycloak will generate a Client ID and Client Secret for your app to use.

Alternative: Using an Existing External OAuth Provider

If your organization already pays for an external OAuth/OIDC provider (like Okta, Microsoft Entra ID, or GitHub) and you don't want to host Keycloak, Red Hat IdM supports External Identity Providers (ipa idp-add). In this reverse setup, users authenticate to the external OAuth provider first, and IdM trusts that OAuth token to grant access to Linux systems.
To give you the exact configuration settings or commands, let me know:
• Where are you planning to host Keycloak (a RHEL virtual machine, OpenShift, or Docker/Podman)?
• Are you using upstream Keycloak or the commercial Red Hat build of Keycloak?
AI responses may include mistakes. Learn more
+5
Sponsored
If you're looking for additional resources on implementing OAuth 2.0, you can explore this developer guide.
Auth0
OAuth2 and OpenID Connect - Professional OAuth 2.0 Guide
Understand OAuth 2.0 and OpenID Connect beyond the steps. Free guide for developers.
SAML Explained
Try Auth0 For Free
• 
Red Hat Documentation
Chapter 2. Using external identity providers to authenticate to ...
You can associate users with external identity providers (IdP) that support the OAuth 2.0 device authorization flow. When these us...
• 
Keycloak
Server Administration Guide
To create a first administrator account, you can: 1. Go to the http://localhost:8080 URL in a web browser 2. Supply a username and...
• 
Keycloak
Can't federate users from Redhat IdM into Redhat SSO
Aug 20, 2021 — OpenID is the alternative. You can use Keycloak to federate users from different sources. This article shows how to federate with ...
Show all

Ok, KeyCloak is the Idp for OAuth2. i have four kvms.  bao (OpenBao), sso (keycloak), tsa (TPM attestation) and a idm (FreeIPA)

With your four-KVM setup, you have a complete, zero-trust identity and secrets architecture where FreeIPA acts as the root of trust, Keycloak bridges modern OAuth2/OIDC, OpenBao manages secrets, and your TPM attestation server (tsa) verifies hardware integrity.

How Your Four KVMs Fit Together


KVM Host	Role	Key Connections & Responsibilities
idm (FreeIPA)	Core Directory & Internal CA	Stores users/groups, issues internal TLS certificates (via Dogtag/Certmonger) for the other three KVMs, and handles host-level DNS/Kerberos.
sso (Keycloak)	OAuth2 / OIDC Identity Provider	Joins the idm domain (enabling SSSD federation), issues OAuth2/OIDC tokens to applications, and enforces MFA.
bao (OpenBao)	Secrets & Encryption Engine	Uses sso (OIDC) to authenticate human admins, and uses tsa to verify machine identities before releasing secrets.
tsa (TPM Attestation)	Hardware Root of Trust	Verifies TPM quotes/PCR measurements from your KVMs (using virtual TPMs/vTPMs) to prove a host hasn't been tampered with before it receives secrets or certificates.

How Your Four KVMs Fit TogetherExport to Sheets

Recommended Integration Blueprint

AI responses may include mistakes. Learn more

i am now added a Card Reader and a CAC/PIV

Adding a CAC/PIV smart card turns your sso (Keycloak) VM into a hardware-backed Multi-Factor Authentication (MFA) gateway for your entire stack.
Because Keycloak sits at the center of your architecture, you only need to configure smart card authentication once on sso. Both bao (OpenBao) and your OAuth2 apps will automatically inherit CAC/PIV security without needing direct smart card support themselves.

How the Authentication Flow Works

1. Mutual TLS (mTLS) at sso. When you visit a login page, your browser prompts for your CAC/PIV PIN and sends the card's X.509 client certificate to Keycloak.
2. Certificate Validation. sso checks the certificate against the DoD/Federal Root & Intermediate CA truststore and verifies revocation status (CRL/OCSP).
3. Identity Mapping (sso → idm). Keycloak extracts a unique identifier from your card—typically the EDIPI (10-digit DoD ID) or User Principal Name (UPN) from the Subject Alternative Name (SAN)—and matches it to your user account synced from idm (FreeIPA).
4. Downstream Access (sso → bao). Once verified, sso issues an OIDC token to bao (OpenBao). You are logged in with hardware-backed phishing-resistant MFA.

Configuration Roadmap Across Your KVMs


1. sso (Keycloak) — Primary Setup

• Import CA Certificates: Load the DoD/Federal Root and Intermediate CA certificates into Keycloak's Java Truststore (truststore.jks) so it trusts your CAC/PIV.
• Require Client Certificates: Configure Keycloak's HTTPS listener (or your reverse proxy in front of it, like Nginx/HAProxy) to request client certificates (ssl_verify_client optional;).
• Configure X.509 Browser Flow: In the Keycloak Admin Console, duplicate the default Browser authentication flow and add the X.509/Validate Username Form execution. Configure it to extract the EDIPI/UPN from the certificate's SAN and map it to the username or custom EDIPI attribute synced from FreeIPA.

2. idm (FreeIPA) — User Attribute Mapping & SSH

• Store the Identifier: Ensure every user in idm has their EDIPI or UPN stored in a consistent LDAP attribute (such as uid or ipaCertMapData), and verify Keycloak's LDAP mapper syncs that field.
• Optional Direct OS Login: If you also want to use your CAC/PIV to SSH directly into your four KVMs (bao, sso, tsa, idm), FreeIPA supports native Smart Card Authentication via ipa-advise config-server-smart-card and certmap rules.

3. bao (OpenBao) & tsa (TPM Attestation) — Zero Changes Needed

• bao: No smart card configuration is required. Because bao trusts sso via OIDC, enforcing CAC login on Keycloak automatically protects OpenBao. (Optional: You can configure Keycloak to include an acr claim in the OIDC token so OpenBao strictly requires a hardware-token login before releasing sensitive secrets).
• tsa: Remains focused on machine/hardware root-of-trust for your KVMs (verifying TPM quotes before bao unseals or issues machine tokens), cleanly separating human hardware identity (CAC/PIV) from host hardware identity (TPM).

Common Gotcha with KVMs

If you are accessing your KVMs from a local workstation browser, you do not need USB passthrough. Your local workstation's browser handles the card reader and PIN prompt, sending only the cryptographic handshake over the network to sso. You only need USB passthrough if you are logging into a GUI directly on one of the KVM consoles.
To help you write the exact configuration files, let me know:
• Are you running a reverse proxy (Nginx, Apache, HAProxy) in front of Keycloak, or exposing Keycloak's HTTPS port directly?
• Which card identifier do you want to map to your FreeIPA usernames (the 10-digit EDIPI or the UPN email)?
AI responses may include mistakes. Learn more

The standard NIST DOD for CAC/PIV/T1 . I think thats the 10 digit EDIPI

Yes, the 10-digit EDIPI (Electronic Data Interchange Personal Identifier) is the standard DoD/NIST identifier used for mapping CAC/PIV certificates to user accounts.
On a standard DoD CAC or PIV card, the 10-digit EDIPI appears in two places on your Authentication certificate:
1. Subject DN (Distinguished Name): At the very end of the Common Name (CN=LAST.FIRST.MIDDLE.1234567890).
2. Subject Alternative Name (SAN): Inside the otherName (msUPN / User Principal Name) field formatted as 1234567890@mil (or @gov for federal PIV).
Using the SAN (1234567890@mil) or extracting the 10 digits with a regular expression is the standard NIST SP 800-157 / DoD approach because it avoids collisions if two people share the exact same name.

How to Map the 10-Digit EDIPI Across Your Stack


1. idm (FreeIPA) — Store the EDIPI

You need a clean place in FreeIPA to store the 10-digit number so Keycloak can look it up:
• Option A (Cleanest): Use the employeeNumber LDAP attribute in FreeIPA (ipa user-mod <username> --employeenumber=1234567890). This keeps human-readable usernames (like jsmith) intact for SSH and Linux logins while storing the EDIPI cleanly.
• Option B (Direct): Make the FreeIPA uid (username) the 10-digit EDIPI itself.

2. sso (Keycloak) — Sync the Attribute

In Keycloak's User Federation (LDAP) settings for idm:
1. Go to the Mappers tab and create a new user-attribute-ldap-mapper.
2. Map the FreeIPA LDAP attribute (employeeNumber) to a Keycloak User Attribute (e.g., edipi).
3. Run a user sync so Keycloak pulls the 10-digit numbers from idm.

3. sso (Keycloak) — Configure the X.509 Authenticator

In your duplicated Browser authentication flow on sso, open the settings for X.509/Validate Username Form and set it to extract the 10 digits:
• User Identity Source: Subject's Common Name (or Subject's e-mail / Subject Alternative Name if matching 1234567890@mil).
• A regular expression to extract user identity:regex
.*?(\d{10})$
Use code with caution.
(If matching the SAN UPN 1234567890@mil, use ^(\d{10})@.* instead).
• User mapping method: Custom Attribute Mapper
• Custom user attribute name: edipi (must match the mapper name from Step 2).

Important CAC/PIV Card Detail: Selecting the Right Cert

A DoD CAC has multiple certificates on it (ID/Authentication, Digital Signature, Encryption). When your browser prompts you to select a certificate:
• Always select the Authentication certificate (often labeled PIV Authentication or ID—it does not have EMAIL in the CN).
• Keycloak should be configured to verify Extended Key Usage (EKU) for Client Authentication (1.3.6.1.5.5.7.3.2) so users cannot accidentally select their Email Signing certificate and get locked out.
To give you the exact Keycloak server flags or reverse proxy snippets, let me know:
• Are you terminating TLS directly on Keycloak or using a reverse proxy (Nginx, Apache, HAProxy) on sso?
• Do you want fallback username/password login enabled on sso if a card isn't inserted, or strict CAC-only authentication?
AI responses may include mistakes. Learn more

Yes, my client, "orion" will be a Dell Laptop that will log into a KVM "kube".

That clarifies the topology cleanly. Since orion (your Dell laptop) is your physical workstation with the smart card reader attached, you don't need any USB passthrough to the KVMs.
Here is how the authentication chain works from orion into kube using your four infrastructure KVMs (sso, idm, bao, tsa):

End-to-End Login Flow (orion → kube)

Show Code
Download diagram SVG
1. Client-Side (orion): Your browser or kubectl CLI (using kubelogin) triggers your local smart card middleware (OpenSC / CoolKey / Windows Minidriver) to prompt for your CAC PIN.
2. Authentication (orion → sso): orion sends your PIV Authentication cert to sso (Keycloak), which extracts your 10-digit EDIPI, matches it to your idm account, and issues an OIDC token.
3. Cluster Access (orion → kube): You present that OIDC token to kube. kube trusts sso and grants you cluster permissions based on your FreeIPA groups (e.g., cluster-admin).
4. Workload & Host Security (kube ↔ bao & tsa): While your human session is verified by sso + CAC, kube pods pull secrets from bao (via Kubernetes OIDC/JWT auth) and tsa verifies kube's virtual TPM state before bao releases sensitive keys.

Configuring kube for Keycloak OIDC

Depending on whether you are accessing kube via a web dashboard or the CLI from orion, you will connect it to sso in two ways:
• Kubernetes API Server (kubectl CLI): Pass the --oidc-issuer-url=https://yourdomain.com and --oidc-client-id=kubernetes flags to kube-apiserver. On orion, install the kubelogin (oidc-login) plugin so running kubectl get pods automatically opens your laptop's browser to do the CAC PIN prompt.
• Web UI (Rancher / OpenShift / Headlamp / K8s Dashboard): Configure it as a standard OIDC client in sso (Client ID: kube-ui). Logging in from orion's browser will seamlessly trigger the CAC prompt.

Local Setup Checklist for orion (Dell Laptop)

To make sure orion presents the CAC smoothly without certificate errors:
• Linux (orion running RHEL/Fedora/Ubuntu): Install opensc and pcsc-lite, and ensure the PKCS#11 module (opensc-pkcs11.so) is loaded in Firefox/Chrome so the browser can see the Dell smart card reader.
• Windows (orion running Windows 11): Windows natively recognizes DoD CACs via the built-in Smart Card Minidriver, and Chrome/Edge will automatically prompt for your PIN.
• DoD CA Trust: Install the DoD Root CA 3 / 5 / 6 certificates into orion's OS trust store so your laptop trusts the certificates presented by sso and kube.
To give you the exact configuration snippets for kube, let me know:
• What Kubernetes distribution is running on kube (vanilla kubeadm, K3s, OpenShift, or RKE2)?
• What OS is running on orion (Windows, RHEL/Fedora, or Ubuntu)?
AI responses may include mistakes. Learn more

this is a internal "home" lab. Not a DoD lab.

Got it—that simplifies things considerably! For an internal homelab, you don't need DoD root bundles, external CRL endpoints, or government-issued cards. You can act as your own Certificate Authority and provision standard PIV smart cards (like a YubiKey 5 or blank JavaCard) using FreeIPA or OpenBao.

How a Homelab PIV Setup Differs


Component	DoD / Enterprise	Your Homelab (idm + sso + bao)
Root CA	External DoD Root CAs (DISA)	Internal CA (FreeIPA's built-in Dogtag CA or OpenBao PKI)
Revocation Checking	Strict external OCSP/CRL responders	Disabled or internal FreeIPA CRL/OCSP
Identifier (EDIPI)	Pre-burned 10-digit DoD number	Any 10-digit ID you assign yourself in the cert's CN or SAN
Smart Card Hardware	Government-issued CAC	YubiKey 5 (PIV applet) or programmable JCOP/JavaCard

How a Homelab PIV Setup DiffersExport to Sheets

Two Clean Ways to Issue Your Homelab PIV Cert

Since you already have both idm (FreeIPA) and bao (OpenBao) running, you can mint your own PIV Authentication certificate locally:

Option A: Use idm (FreeIPA) as Your Internal CA (Easiest)

FreeIPA includes a full Certificate Authority out of the box and already stores your user accounts.
1. Generate a key on your card from orion using ykman piv keys generate (if using a YubiKey) or pkcs11-tool (for generic smart cards) in Slot 9a (PIV Authentication).
2. Create a CSR with your chosen 10-digit EDIPI in the Common Name (e.g., CN=DOE.JOHN.A.1234567890).
3. Sign it with FreeIPA (ipa cert-request) and load the signed certificate onto the card.
4. Trust on sso: Export FreeIPA's root CA (/etc/ipa/ca.crt) and import it into Keycloak's truststore on sso.

Option B: Use bao (OpenBao PKI Engine)

If you prefer keeping bao as your root of trust for certificates:
1. Enable the PKI Secrets Engine on bao to create an internal Root and Intermediate CA.
2. Issue a client authentication certificate with Client Auth Extended Key Usage (1.3.6.1.5.5.7.3.2) and your 10-digit ID.
3. Import bao's CA certificate into sso (Keycloak) and orion (your Dell laptop).

Keycloak (sso) Tweaks for a Homelab

When configuring the X.509/Validate Username Form on sso for a home environment, make sure to adjust these two settings so you don't lock yourself out:
• Disable CRL/OCSP Checking: Unless you specifically stand up an OCSP responder on idm, leave CRL Checking and OCSP Checking set to OFF in Keycloak's X.509 authenticator settings—otherwise Keycloak will reject your card when it can't reach a revocation server.
• Keep a Fallback Login: Keep standard username/password enabled as an Alternative execution in your Keycloak Browser flow (or keep the default admin local account accessible) while testing your card reader from orion.
To give you the exact commands to provision your card from orion, let me know:
• What smart card or token are you using (e.g., a YubiKey 5, a blank JavaCard/smart card, or an existing PIV card)?
• Do you want idm (FreeIPA) or bao (OpenBao) to act as the Certificate Authority that signs your card?
AI responses may include mistakes. Learn more

who should be the root CA authority, another kvm?

Do not build another KVM for a Root CA—make bao (OpenBao) your Root CA, or let idm (FreeIPA) handle it.
In a homelab with idm, sso, bao, and tsa already running, adding a fifth VM just to act as a Certificate Authority adds maintenance overhead without meaningful security gains. Both bao and idm already include enterprise-grade PKI engines.

Best Choice: Use bao (OpenBao) as Your Root & Intermediate CA

I recommend making bao your Root CA (with an Intermediate CA inside bao for day-to-day signing) and having idm and sso trust it.
• Cleanest Separation of Duties: bao is already your cryptographic vault and secrets manager. Centralizing your Root CA inside bao's PKI secrets engine keeps all cryptographic keys and automated rotation in one place.
• Modern Automation (cert-manager): Since you have a kube KVM, Kubernetes' cert-manager has native support for Vault/OpenBao PKI. kube can automatically request and renew TLS certificates directly from bao without manual intervention.
• Easy PIV Signing: You can configure a dedicated PKI role in bao specifically for signing your smart card's PIV Authentication CSR with a 10-digit EDIPI and a 1-to-3 year lifespan.

How the Trust Hierarchy Connects Across Your Existing KVMs


Role	Where It Lives	What It Does
Root & Intermediate CA	bao (OpenBao)	Holds the offline/protected Root CA and signs intermediate/leaf certs via its PKI engine.
Directory & Host Auth	idm (FreeIPA)	Installed as a subordinate CA signed by bao (or simply trusts bao's Root CA) to issue Linux host/service certs.
User SSO & PIV Validation	sso (Keycloak)	Imports bao's Root CA into its truststore so it trusts your PIV smart card when orion logs in.
Workloads & Ingress	kube (Kubernetes)	Uses cert-manager to automatically pull short-lived TLS certs from bao.
Client Workstation	orion (Dell Laptop)	Trusts bao's Root CA in its OS/browser store so all internal HTTPS pages show a valid lock icon.

How the Trust Hierarchy Connects Across Your Existing KVMsExport to Sheets

Alternative: When to Use idm (FreeIPA) Instead

Choose idm as your Root CA only if you want zero PKI setup work right now. FreeIPA automatically generates a fully functional Root CA (Dogtag) during ipa-server-install, and every Linux KVM you enroll with ipa-client-install automatically trusts it and gets free host certificates via certmonger.
Note: If you ever want a true "air-gapped" Root CA for learning purposes, you don't need a full KVM—you can generate the Root CA key once using openssl or step-cli on an encrypted USB drive, sign an Intermediate CA in bao, and store the USB drive in a drawer.
If you'd like to set this up, let me know:
• Do you want to configure bao as the Root CA (with idm trusting it) or keep idm's built-in CA?
• What smart card hardware are you provisioning from orion (YubiKey, JavaCard, etc.) so I can give you the exact CSR and signing commands?
AI responses may include mistakes. Learn more

yes, bao for the Root CA

Making bao (OpenBao) your Root CA gives you a centralized, automated PKI for your entire homelab. Following best practices, you will create a Root CA inside bao and immediately sign an Intermediate CA (also inside bao) so your Root key stays protected while the Intermediate CA signs certificates for sso, kube, idm, and your PIV smart card.

Step 1: Initialize the Root & Intermediate CA on bao

Run these commands from an authenticated bao CLI session (ensure BAO_ADDR and BAO_TOKEN are set):
bash
# 1. Enable the Root PKI engine (10-year max lease)
bao secrets enable -path=pki pki
bao secrets tune -max-lease-ttl=87600h pki

# 2. Generate the internal Root CA and save the public cert
bao write -field=certificate pki/root/generate/internal \
    common_name="Homelab Root CA" \
    issuer_name="homelab-root" \
    ttl=87600h > homelab_root_ca.crt

# 3. Configure Root CA URLs
bao write pki/config/urls \
    issuing_certificates="https://yourdomain.local" \
    crl_distribution_points="https://yourdomain.local"

# 4. Enable the Intermediate PKI engine (5-year max lease)
bao secrets enable -path=pki_int pki
bao secrets tune -max-lease-ttl=43800h pki_int

# 5. Generate Intermediate CSR and sign it with the Root CA
bao write -format=json pki_int/intermediate/generate/internal \
    common_name="Homelab Intermediate CA" \
    issuer_name="homelab-intermediate" \
    | jq -r '.data.csr' > pki_intermediate.csr

bao write -format=json pki/root/sign-intermediate \
    issuer_ref="homelab-root" \
    csr=@pki_intermediate.csr \
    format=pem_bundle ttl="43800h" \
    | jq -r '.data.certificate' > intermediate.cert.pem

# 6. Import the signed Intermediate certificate back into pki_int
bao write pki_int/intermediate/set-signed certificate=@intermediate.cert.pem
Use code with caution.

Step 2: Create a PKI Role for Your PIV Smart Card

Next, create a role in pki_int specifically tailored for signing PIV Authentication certificates (with Client Auth EKU and no domain restrictions so CN=LAST.FIRST.MIDDLE.1234567890 is allowed):
bash
bao write pki_int/roles/piv-user \
    issuer_ref="homelab-intermediate" \
    allow_any_name=true \
    enforce_hostnames=false \
    server_flag=false \
    client_flag=true \
    key_usage="DigitalSignature,KeyEncipherment" \
    ext_key_usage="ClientAuth" \
    max_ttl="8760h"
Use code with caution.

Step 3: Distribute homelab_root_ca.crt Across Your Lab

Copy homelab_root_ca.crt (and intermediate.cert.pem) to your other machines so every component trusts certificates signed by bao:
1. sso (Keycloak): Import both homelab_root_ca.crt and intermediate.cert.pem into Keycloak's Java truststore (keytool -importcert -alias homelab-root -file homelab_root_ca.crt -keystore /opt/keycloak/conf/truststore.jks). This allows sso to validate your PIV smart card during mTLS login.
2. orion (Dell Laptop): Add homelab_root_ca.crt to your OS trust store (and Firefox's certificate manager, if used) so your browser trusts sso, bao, and kube without security warnings.
3. idm (FreeIPA): Add homelab_root_ca.crt to FreeIPA's trusted CA store via ipa-cacert-manage install homelab_root_ca.crt followed by ipa-certupdate on your enrolled Linux KVMs.

Step 4: Sign Your Smart Card CSR

Once you generate a private key on your smart card from orion and export the CSR (piv_auth.csr) with your 10-digit EDIPI in the Common Name, sign it with bao:
bash
bao write -format=json pki_int/sign/piv-user \
    csr=@piv_auth.csr \
    common_name="DOE.JOHN.A.1234567890" \
    ttl="8760h" | jq -r '.data.certificate' > piv_auth.crt
Use code with caution.
You can then import piv_auth.crt back onto Slot 9a of your smart card.
To give you the exact commands for generating the key on your card and loading piv_auth.crt, let me know:
• What smart card or token you are using (YubiKey 5, generic JavaCard/OpenSC, etc.)?
• Whether you want to set up cert-manager on kube next to automatically issue ingress TLS certificates from this new pki_int engine.

