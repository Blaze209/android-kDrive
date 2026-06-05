# [CRITICAL] Arbitrary File Read (Internal Data Leak) via Exported Activities

## Vulnerable Code
1. `app/src/main/java/com/infomaniak/drive/ui/SaveExternalFilesActivity.kt` — `store()` and `storeFiles()`
2. `app/src/main/java/com/infomaniak/drive/ui/fileList/preview/PreviewPDFActivity.kt` — `PreviewPDFHandler.getFileForPrint()`

## Root Cause
Multiple exported activities in the kDrive app accept external `Uri` objects via Intents without proper validation. These activities subsequently use `contentResolver.openInputStream(uri)` to read the data.

Specifically:
- `SaveExternalFilesActivity` handles `Intent.ACTION_SEND` and uses the `EXTRA_STREAM` Uri.
- `PreviewPDFActivity` handles `Intent.ACTION_VIEW` for PDF files and uses the Intent data Uri.

Because the activity runs with the kDrive app's privileges, it can access its own private data directories. A malicious application can provide a `file://` URI pointing to kDrive's internal storage (e.g., its databases or shared preferences). If a user is tricked into clicking the "Save" button, kDrive will read the specified internal file and upload it to the user's kDrive account (or even a folder controlled by the attacker if shared with the victim).

## Attack Path
1.  **Preparation**: The attacker identifies a sensitive internal file in the kDrive app, such as `/data/data/com.infomaniak.drive/databases/user_database`, which contains OAuth access tokens.
2.  **Trigger**: The attacker's malicious app launches `com.infomaniak.drive.ui.SaveExternalFilesActivity` with:
    *   Action: `android.intent.action.SEND`
    *   Extra `Intent.EXTRA_STREAM`: `file:///data/data/com.infomaniak.drive/databases/user_database`
    *   (Optional) Extras for `userId`, `driveId`, and `folderId` to pre-select a target folder sharing with the attacker.
3.  **Victim Interaction**: The victim sees the kDrive "Save" interface. Since it looks like a legitimate kDrive screen, they might click "Save" without suspicion.
4.  **Exfiltration**: `SaveExternalFilesActivity` calls `contentResolver.openInputStream()` on the malicious URI, reads the internal database, and triggers an upload via `UploadWorker`.
5.  **Payload Retrieval**: The attacker retrieves the uploaded `user_database` from the kDrive folder and extracts the OAuth access tokens.

## PoC
```bash
./run_poc.sh
# Expected output: The kDrive app opens the "Save to kDrive" screen for the 'user_database' file.
```

Another PoC for `PreviewPDFActivity`:
```bash
adb shell am start \
    -n com.infomaniak.drive/com.infomaniak.drive.ui.fileList.preview.PreviewPDFActivity \
    -a android.intent.action.VIEW \
    -d "file:///data/data/com.infomaniak.drive/databases/user_database" \
    -t "application/pdf"
```
If the user then selects "Print", the internal database will be copied to the `upload_media` cache directory (accessible via kDrive's FileProvider) or sent to a print service.

## Impact
This vulnerability allows for the theft of highly sensitive information, including OAuth access tokens for all logged-in accounts. An attacker with these tokens can gain full unauthorized access to the victim's Infomaniak kDrive files and potentially other Infomaniak services.

## Fix
The app should validate that the incoming URI does not point to its own private data directories. Additionally, it should restrict the accepted URI schemes to `content://` from trusted providers or external storage.

```kotlin
// Example fix in SaveExternalFilesActivity.kt
private fun isUriSafe(uri: Uri): Boolean {
    val path = uri.path ?: return true
    if (uri.scheme == ContentResolver.SCHEME_FILE) {
        val file = File(path)
        val internalDir = context.filesDir.parentFile?.absolutePath ?: ""
        if (file.absolutePath.startsWith(internalDir)) {
            return false
        }
    }
    // Further checks for content:// Uris pointing to internal providers
    return true
}
```

## Status
CONFIRMED
