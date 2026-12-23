---
sidebar_position: 10
---

# Help

## Ask Claude for help

If something does not work, click **Ask Claude…** on the failed start, or in an error message.
**Claude** opens with the problem and the path of the log: in **Chat** in a new tab, in **Terminal** in a new tab.
To ask without an error, select **Help > Ask Claude…**.

## Check the requirements

Select **Code Grail > Check Requirements…**. The page shows the items that are missing, and installs them. See [Requirements](start.md#requirements).

## A container does not start

1. Read the log in the editor area. It stays open after a failed start.
2. If a program is missing or old in the container, click **Rebuild Image** in **Containers** of **Settings**. This stops all editors.
3. If an install or a build cannot reach a host, look at **Network Access** of the project. See [the network connections of a container](sandbox.md#see-the-network-connections-of-a-container).

## Report a bug

1. Click **Copy Log** in the editor area.
2. Remove private data from the log, like the names of your projects.
3. Open an issue on [GitHub](https://github.com/cgrail/code-grail/issues).
