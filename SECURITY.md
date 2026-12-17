# Security policy

The initial source candidate is under validation; there is no stable supported release yet.

Please do not post credentials, real Claude transcripts, profile settings, session IDs, or unsanitized health output in public issues. For a suspected security issue, use GitHub's private vulnerability reporting under the repository Security tab if enabled. Otherwise open a minimal public issue requesting a private reporting channel without exposing exploit details or sensitive information.

The plugin is a local observer of Claude Code transcripts. The optional statusline bridge stores allowlisted usage and context values and a workspace path in a local cache. It does not collect prompts or authentication tokens or make outbound requests. Keep profile cache directories private and do not commit them.

Do not use logs from accounts you do not control. Refer to the [user guide](docs/USER_GUIDE.md#data-privacy-and-limitations) for data retention limitations.
