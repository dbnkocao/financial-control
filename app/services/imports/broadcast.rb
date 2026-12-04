# Pushes an import's new status to the pages that show it: its own page and the imports list.
class Imports::Broadcast
  def initialize(import)
    @import = import
  end

  def call
    Turbo::StreamsChannel.broadcast_replace_to(
      import,
      target: ActionView::RecordIdentifier.dom_id(import),
      partial: "imports/import",
      locals: { import: }
    )
    Turbo::StreamsChannel.broadcast_replace_to(
      [ import.user, :imports ],
      target: ActionView::RecordIdentifier.dom_id(import, :row),
      partial: "imports/row",
      locals: { import: }
    )
  end

  private
    attr_reader :import
end
