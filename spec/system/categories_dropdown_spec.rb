require "rails_helper"

RSpec.describe "Categorias dropdown", type: :system do
  it "expands to reveal Categorias and Regras, and collapses again" do
    user = create(:user)
    sign_in_as user

    visit accounts_path
    expect(page).to have_no_link("Regras", visible: :visible)

    find("button", text: "Categorias").click
    expect(page).to have_link("Categorias", visible: :visible)
    expect(page).to have_link("Regras", visible: :visible)

    find("button", text: "Categorias").click
    expect(page).to have_no_link("Regras", visible: :visible)
  end

  it "starts expanded when already on a categories page" do
    user = create(:user)
    sign_in_as user

    visit category_rules_path

    expect(page).to have_link("Regras", visible: :visible)
  end
end
