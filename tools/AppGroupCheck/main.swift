let appID = "com.jevchat.jarvis"
let reSignedID = appID + ".AB12CD34EF"

for suffix in ["", ".keyboard", ".live"] {
    precondition(JevAppGroup.identifier(for: appID + suffix) == "group." + appID)
    precondition(JevAppGroup.identifier(for: reSignedID + suffix) == "group." + reSignedID)
}
precondition(JevAppGroup.identifier(for: nil) == "group." + appID)
precondition(JevAppGroup.identifier(for: "com.example.test") == "group." + appID)
print("App Group checks passed")
