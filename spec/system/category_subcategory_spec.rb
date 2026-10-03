require "rails_helper"

RSpec.describe "Subcategory form", type: :system do
  it "saves a subcategory when a parent is chosen and inherits the parent's kind" do
    user = create(:user)
    parent = create(:category, user: user, name: "Alimentação", kind: "expense")
    sign_in_as user

    visit new_category_path
    fill_in "Nome", with: "Mercado"
    select "Alimentação", from: "Categoria-mãe"

    expect(page).to have_no_field("Tipo", visible: :visible)
    click_button "Salvar"

    expect(page).to have_current_path(categories_path)
    subcategory = user.categories.find_by!(name: "Mercado")
    expect(subcategory.parent).to eq(parent)
    expect(subcategory.kind).to eq("expense")
  end

  it "shows the kind field again when the parent is cleared" do
    user = create(:user)
    create(:category, user: user, name: "Alimentação")
    sign_in_as user

    visit new_category_path
    select "Alimentação", from: "Categoria-mãe"
    expect(page).to have_no_field("Tipo", visible: :visible)

    select "", from: "Categoria-mãe"
    expect(page).to have_field("Tipo", visible: :visible, disabled: false)
  end
end
