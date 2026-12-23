import Foundation

/// What syncing needs from the app.
@MainActor
public protocol CampaignSyncHost: AnyObject {
    var library: Library { get set }
    /// The fight on screen, which a change from another device must not replace mid-turn.
    var activeSessionID: UUID? { get }
    /// Where handout images are kept.
    var handoutImages: ArtStore? { get }
    /// Where the PDFs of sessions' kept forms are, a folder of their own: a build from before kept forms sweeps
    /// the handouts' folder of every file it doesn't know.
    var formFiles: ArtStore? { get }
    /// Whether the user deleted the app's iCloud data; the shared library keeps this for all zones.
    var isCloudSyncPaused: Bool { get }
    func pauseCloudSync()
    /// Files of records the library already has arrived, so views that lacked them can show them.
    func filesArrived()
    /// Syncing is done for now: on the iPad in the background, the shared library must be closed again.
    func finishCloudSyncWork()
    /// Writes the library to disk now: a suspended app wouldn't reach a save scheduled for later.
    func saveNow()
    /// Whether iCloud has changes from a newer version of the app, which wait here until this one is updated.
    var needsUpdateToSync: Bool { get set }
}
