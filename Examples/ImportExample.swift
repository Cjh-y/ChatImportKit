import Foundation
import ChatImportKit

// ============================================================
// ChatImportKit — Basic Import Example
// ============================================================
// This example demonstrates the three-step import workflow:
//   1. Register importers with ImporterRegistry
//   2. Auto-detect and import
//   3. Export as JSON
// ============================================================

// Step 1: Set up the registry
let registry = ImporterRegistry()
registry.register(WeChatImporter(ownerDisplayName: "Me"))

// Step 2: Provide a backup path
let backupPath = "/path/to/your/wechat/Backup"
let backupURL = URL(fileURLWithPath: backupPath)

// Step 3: Find the right importer
guard let importer = registry.findImporter(for: backupURL) else {
    print("❌ No importer found for: \(backupPath)")
    exit(1)
}

print("✅ Found importer: \(importer.displayName) v\(importer.version)")

// Step 4: Import
do {
    let database = try importer.importChats(from: backupURL)
    
    print("📊 Imported \(database.chats.count) chats")
    print("   Platform: \(database.platform)")
    print("   Owner: \(database.owner.displayName) (\(database.owner.id))")
    
    // Step 5: Export as JSON
    let json = try database.toJSON()
    print("\n📄 JSON output (\(json.count) chars):")
    print(json.prefix(500))
    
} catch {
    print("❌ Import failed: \(error.localizedDescription)")
    exit(1)
}
EOF
echo "ImportExample.swift created"