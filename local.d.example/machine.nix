# Copy local.d.example to local.d (gitignored) and describe this machine.
# `switch` with no argument builds the `local` target from these values.
{
  system = "aarch64-darwin"; # or "x86_64-darwin"
  username = "mike"; # macOS short user name
  # hostname = "my-mac"; # optional: sets HostName, ComputerName and LocalHostName
}
