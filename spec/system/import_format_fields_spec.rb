require "rails_helper"

RSpec.describe "Import format field visibility", type: :system do
  it "shows only the fields for the selected file type" do
    user = create(:user)
    sign_in_as user

    visit new_import_format_path
    expect(page).to have_no_field("Cabeçalho do CSV", visible: :visible)
    expect(page).to have_no_field("Padrão da linha", visible: :visible)

    select "CSV", from: "Tipo de arquivo"
    expect(page).to have_field("Cabeçalho do CSV", visible: :visible)
    expect(page).to have_no_field("Padrão da linha", visible: :visible)

    select "PDF", from: "Tipo de arquivo"
    expect(page).to have_no_field("Cabeçalho do CSV", visible: :visible)
    expect(page).to have_field("Padrão da linha", visible: :visible)
  end

  it "shows the fields matching the saved file type when editing" do
    user = create(:user)
    format = create(:import_format, :cartao_xp, user: user)
    sign_in_as user

    visit edit_import_format_path(format)

    expect(page).to have_field("Padrão da linha", visible: :visible)
    expect(page).to have_no_field("Cabeçalho do CSV", visible: :visible)
  end
end
