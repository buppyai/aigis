The existing `generate-ca.sh` already does exactly what you're asking for — it's a complete script that:

1. **Generates a 4096-bit RSA private key** for the root CA
2. **Creates a self-signed X.509 certificate** with proper CA extensions (`basicConstraints = critical, CA:true`, `keyUsage = critical, digitalSignature, cRLSign, keyCertSign`)
3. **Outputs a `.mobileconfig` profile** with the CA cert embedded for iOS installation
4. **Initializes a CA directory structure** for signing server certs later

It's located at `scripts/generate-ca.sh` and is already functional. The companion `build-profile.sh` uses it to generate full or light mobileconfig profiles from the templates in `configs/`.

**Key details of the existing script:**

| Feature | Value |
|---|---|
| Key size | 4096-bit RSA |
| Validity | 10 years (3650 days) |
| Digest | SHA-256 |
| Output key | `certificates/aigis-root-ca.key` |
| Output cert | `certificates/aigis-root-ca.pem` |
| Output profile | `certificates/aigis-root-ca.mobileconfig` |
| Backup | Auto-backs up existing certs before overwrite |

The mobileconfig uses `com.apple.security.root` payload type, which is the correct type for installing a trusted root CA on iOS. After installation, the user still needs to manually enable full trust in **Settings > General > About > Certificate Trust Settings**.

Is there something specific you'd like changed or added to the existing script?
