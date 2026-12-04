# A worker that dies mid-job (crash, deploy, database outage) leaves its import
# in pending/processing forever, which also blocks deleting it.
class Imports::FailStale
  def call
    Import.stale.find_each do |import|
      abandon(import)
    end
  end

  private
    def abandon(import)
      abandoned = import.with_lock do
        if import.pending? || import.processing?
          import.abandon
          true
        end
      end

      if abandoned
        broadcast(import)
        ImportNotificationJob.perform_later(import)
      end
    end

    def broadcast(import)
      Turbo::StreamsChannel.broadcast_replace_to(
        import,
        target: ActionView::RecordIdentifier.dom_id(import),
        partial: "imports/import",
        locals: { import: import }
      )
    end
end
