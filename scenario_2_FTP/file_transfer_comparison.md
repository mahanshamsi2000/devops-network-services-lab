# FTP vs SFTP vs SCP

## 1. Introduction

FTP, SFTP, and SCP are used to transfer files between computers. They differ in security, encryption, authentication, and use cases.

## 2. FTP (File Transfer Protocol)

**Default control port:** TCP 21

FTP uses separate control and data connections. Standard FTP does not encrypt usernames, passwords, or transferred data.

### Advantages
- Widely supported by operating systems and FTP clients.
- Simple for basic file transfers.
- Supports upload, download, and directory listing.

### Disadvantages
- Does not encrypt usernames or passwords.
- Transferred data is not encrypted.
- Separate connections can complicate firewall configuration.
- Unsuitable for sensitive data over untrusted networks.

### Example commands

Connect: `ftp 192.168.1.10`

Commands inside the FTP prompt:
- `ls` - list remote files
- `put report.txt` - upload a file
- `get report.txt` - download a file
- `bye` - disconnect

## 3. SFTP (SSH File Transfer Protocol)

**Default port:** TCP 22

SFTP transfers files through an encrypted SSH connection.

### Advantages
- Encrypts authentication and transferred data.
- Uses SSH authentication.
- Supports upload, download, and directory listing.
- Uses a single SSH connection.

### Disadvantages
- Requires an SSH server with SFTP support.
- Requires appropriate user permissions.
- Not directly compatible with traditional FTP servers.

### Example commands

Connect: `sftp username@192.168.1.10`

Commands inside the SFTP prompt:
- `ls` - list remote files
- `put report.txt` - upload a file
- `get report.txt` - download a file
- `bye` - disconnect

## 4. SCP (Secure Copy Protocol)

**Default port:** TCP 22

SCP securely copies files between computers using SSH.

### Advantages
- Encrypts file transfers.
- Uses SSH authentication.
- Simple command-line usage.
- Suitable for automated file copying.

### Disadvantages
- Primarily designed for copying files.
- Does not provide interactive file browsing.
- Requires SSH access and appropriate permissions.

### Example commands

Upload: `scp report.txt username@192.168.1.10:/home/username/`

Download: `scp username@192.168.1.10:/home/username/report.txt .`

## 5. Comparison Table

| Feature | FTP | SFTP | SCP |
|---|---|---|---|
| Default port | TCP 21 | TCP 22 | TCP 22 |
| Encryption | No | Yes | Yes |
| Authentication | Username/password | SSH authentication | SSH authentication |
| Directory listing | Yes | Yes | No interactive browsing |
| Upload/download | Yes | Yes | Yes |
| Security | Low | High | High |

**Note:** Modern OpenSSH versions use SFTP internally for SCP transfers by default. SCP remains a separate command and usage model.

## 6. Use Cases

- **FTP:** Suitable for isolated test environments and legacy systems where encryption is not required.
- **SFTP:** Recommended for secure file transfers when remote directory browsing and file management are needed.
- **SCP:** Useful for quickly copying files between Linux servers and automating simple transfers.

## 7. Security Considerations

- Prefer SFTP or SCP instead of unencrypted FTP for sensitive data.
- Use strong authentication.
- Restrict access to authorized users.
- Apply appropriate file and directory permissions.
- Keep server software updated.

## 8. Conclusion

FTP is simple and widely supported, but standard FTP does not encrypt credentials or transferred data. SFTP and SCP provide encrypted file transfers through SSH.

SFTP is a good choice for secure file management. SCP is useful for simple and automated file copying. For production environments and sensitive information, SFTP or SCP should be preferred over unencrypted FTP.
