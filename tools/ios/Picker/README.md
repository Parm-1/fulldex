# FullDex Picker for Shortcuts

This small iOS 16+ app adds a searchable game parameter to Shortcuts. Install
and sign the companion as a standalone app so the system registers its action.
Install the matching FullDex build inside LiveContainer and keep LiveContainer’s
Shortcuts extensions when signing it.

1. Start FullDex once so it writes `FullDex Shortcuts/FullDex-Games.json` in
   its Documents folder.
2. In LiveContainer, select your FullDex data container. Hold FullDex, then use
   **Add to Home Screen → Copy Launch URL**. The URL must include
   `container-folder-name` so a later change to LiveContainer’s default
   data container cannot retarget the shortcut.
3. Open FullDex Picker. Paste the URL and tap **Save Launch URL**. Tap **Choose
   FullDex Shortcuts Folder** and select the folder inside that same guest
   container’s Documents folder. LiveContainer’s **Open Data Folder** shows
   the location in Files.
4. In Apple Shortcuts, add **Get FullDex Game Launch URL** from **FullDex Picker**.
   Tap **Game** to search the exported library. For a picker on each run, set
   **Game** to **Ask Each Time**.
5. Add LiveContainer’s **Launch App** action. Set **Launch URL** to the output
   from **Get FullDex Game Launch URL**. Run the shortcut and confirm the guest
   opens the chosen game before adding it to the Home Screen.

The companion checks for updated catalog data when Shortcuts asks for games.
If Files access is unavailable, Shortcuts uses the last validated copy. Open
the companion and tap **Refresh Saved List** to check access and the saved time.
Choose the folder again if it has moved or its Files permission expired. If
your guest data folder is unavailable in Files, you can copy the exported
`FullDex Shortcuts` folder to an available Files location and select that copy.
Re-copy it after changing your library. After changing the launch target,
choose the matching folder again and update existing shortcuts’ game selections.

The signed test IPA is produced with Xcode from the repository root.

```sh
bash tools/ios/Picker/build.sh
```

Output goes to `build-picker/FullDex-Picker.ipa` with its SHA-256 in
`build-picker/SHA256SUMS.txt`. Pass the optional producer fixture file as the
first argument to run the same catalog parser and launch URL composition on
three exported sample games. The build checks the App Intents metadata, arm64
executable, ZIP and ad hoc signature. For installation, sign with the same
standalone sideloading tool you use for LiveContainer.
