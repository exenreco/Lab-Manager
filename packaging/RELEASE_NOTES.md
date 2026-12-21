Lab Manager 0.1.0 Alpha 6

### SSH monitoring
- Verify a device’s SSH fingerprint directly in Monitoring when saving a password or setting up key access. You no longer need to open Terminal first.
- If a device already has credentials, refresh the selected device to request verification. Compare the fingerprint with a trusted source before accepting.
- Scheduled checks stay silent and changed host keys remain blocked.

### macOS
- Removed the private window blur API that blocked Mac App Store review.

### Installation
Back up your inventory before updating. Windows builds use a fresh self-signed test certificate. It differs from Alpha 5 and does not establish a publicly trusted publisher. The macOS disk images are ad hoc signed. Android packages are test previews, and iOS device archives require signing before installation. Use SHA256SUMS.txt to verify downloads.
