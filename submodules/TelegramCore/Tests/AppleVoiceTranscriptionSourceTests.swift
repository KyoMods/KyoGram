import XCTest
import Postbox
@testable import TelegramCore

final class AppleVoiceTranscriptionSourceTests: XCTestCase {
    private func audio(_ resourceId: Int64, voice: Bool = true) -> TelegramMediaFile {
        return TelegramMediaFile(fileId: MediaId(namespace: Namespaces.Media.CloudFile, id: resourceId), partialReference: nil, resource: LocalFileMediaResource(fileId: resourceId), previewRepresentations: [], videoThumbnails: [], immediateThumbnailData: nil, mimeType: "audio/ogg", size: nil, attributes: [.Audio(isVoice: voice, duration: 1, title: nil, performer: nil, waveform: nil)], alternativeRepresentations: [])
    }

    private func message(_ file: TelegramMediaFile?, attributes: [MessageAttribute] = []) -> Message {
        // Same message identity across edits; only the attachment/attributes change.
        let peer = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(1))
        return Message(stableId: 1, stableVersion: 0, id: MessageId(peerId: peer, namespace: Namespaces.Message.Cloud, id: 8), globallyUniqueId: nil, groupingKey: nil, groupInfo: nil, threadId: nil, timestamp: 1, flags: [.Incoming], tags: [], globalTags: [], localTags: [], customTags: [], forwardInfo: nil, author: nil, text: "caption", attributes: attributes, media: file.map { [$0] } ?? [], peers: SimpleDictionary(), associatedMessages: SimpleDictionary(), associatedMessageIds: [], associatedMedia: [:], associatedThreadInfo: nil, associatedStories: [:])
    }

    private func store(_ message: Message, expected: MediaResourceId?) -> PostboxUpdateMessage {
        return updatedLocallyTranscribedAudio(message, text: "recognized", isFinal: true, error: nil, expectedVoiceResourceId: expected)
    }

    func testKeepsMatchingVoiceAndItsCaption() {
        let voice = self.audio(1)
        guard case let .update(updated) = self.store(self.message(voice), expected: voice.resource.id) else { return XCTFail("Matching voice must be written") }
        XCTAssertEqual(updated.text, "caption")
        XCTAssertEqual(updated.attributes.compactMap { ($0 as? AudioTranscriptionMessageAttribute)?.text }, ["recognized"])
    }

    func testSkipsReplacedRemovedReclassifiedAndViewOnceAttachments() {
        let original = self.audio(1)
        let currentVersions = [
            self.message(self.audio(2)),
            self.message(nil),
            self.message(self.audio(1, voice: false)),
            self.message(original, attributes: [AutoclearTimeoutMessageAttribute(timeout: viewOnceTimeout, countdownBeginTime: nil)])
        ]
        for message in currentVersions {
            guard case .skip = self.store(message, expected: original.resource.id) else { return XCTFail("Stale transcription must not modify the current message") }
        }
    }

    func testUntargetedUpstreamStoreIsNotRestrictedToVoice() {
        guard case .update = self.store(self.message(nil), expected: nil) else { return XCTFail("Other transcription routes retain their own eligibility rules") }
    }
}
