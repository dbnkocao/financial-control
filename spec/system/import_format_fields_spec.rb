require "rails_helper"

RSpec.describe "Import format field visibility", type: :system do
  it "shows only the fields for the selected file type" do
    user = create(:user)
    sign_in_as user

    visit new_import_format_path
    expect(page).to have_no_field("Csv header", visible: :visible)
    expect(page).to have_no_field("Line pattern", visible: :visible)

    select "csv", from: "File type"
    expect(page).to have_field("Csv header", visible: :visible)
    expect(page).to have_no_field("Line pattern", visible: :visible)

    select "pdf", from: "File type"
    expect(page).to have_no_field("Csv header", visible: :visible)
    expect(page).to have_field("Line pattern", visible: :visible)
  end

  it "shows the fields matching the saved file type when editing" do
    user = create(:user)
    format = create(:import_format, :cartao_xp, user: user)
    sign_in_as user

    visit edit_import_format_path(format)

    expect(page).to have_field("Line pattern", visible: :visible)
    expect(page).to have_no_field("Csv header", visible: :visible)
  end
end
