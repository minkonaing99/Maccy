import Foundation
import SwiftData

@Model
class HistoryItemContent {
  var type: String = ""
  // Large blobs live in side files and load only when read, so listing history does not pull every image into memory.
  @Attribute(.externalStorage) var value: Data?
  // Lets dedupe rule out different contents without reading the blob. 0 means unknown (older rows).
  var byteCount: Int = 0

  @Relationship
  var item: HistoryItem?

  init(type: String, value: Data? = nil) {
    self.type = type
    self.value = value
    self.byteCount = value?.count ?? 0
  }
}
