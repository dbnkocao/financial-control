require "rails_helper"
require "turbo/broadcastable/test_helper"

RSpec.describe Imports::Broadcast do
  include Turbo::Broadcastable::TestHelper

  it "replaces the import on its own page and its row on the owner's imports list" do
    import = create(:import, status: "completed", imported_count: 3, skipped_count: 1)

    described_class.new(import).call

    page = capture_turbo_stream_broadcasts(import).sole
    expect([ page["action"], page["target"] ]).to eq([ "replace", "import_#{import.id}" ])
    expect(page.to_html).to include('data-import-status="completed"')

    row = capture_turbo_stream_broadcasts([ import.user, :imports ]).sole
    expect([ row["action"], row["target"] ]).to eq([ "replace", "row_import_#{import.id}" ])
    expect(row.css("td").first(5).map { it.text.strip }).to eq([ import.account.name, I18n.l(import.created_at, format: "%d/%m/%Y %H:%M"), "Concluído", "3", "1" ])
  end
end
