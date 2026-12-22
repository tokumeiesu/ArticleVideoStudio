# 00.136 TimelineFolderScope

Secondary timeline now has its own transient folder scope per workspace. Primary retains the historical shared folder target for hierarchy/pool commands. Folder navigation, child creation, folder duplication and registered-folder drops use the invoking timeline scope. Removed or invalid scopes are pruned; project/profile replacement clears secondary scopes. Scope does not persist across app restarts. Vertical scroll lock only applies to the active gesture owner. Flutter execution not verified.
