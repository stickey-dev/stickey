# Security

SticKey posts and observes keyboard events on the user's Mac to hold one modifier key. It makes no
network connections. Its optional HTTP remote is off by default, listens on the local network only
while enabled, and requires a secret token on every request.

If you find a vulnerability (for example a way to trigger the remote without the token, or SticKey
reacting to keys other than the chosen one), please report it privately via **GitHub → Security →
Report a vulnerability** on this repository rather than opening a public issue, or email hello@stickey.dev.
