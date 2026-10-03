require "rails_helper"

RSpec.describe "Main journey", type: :system do
  it "signs up, imports the XP statement, categorizes an installment and sees it in the due month report" do
    perform_enqueued_jobs do
      visit new_registration_path
      fill_in "E-mail", with: "pessoa@example.com"
      fill_in "Senha", with: "senha-segura"
      fill_in "Confirmação da senha", with: "senha-segura"
      click_on "Criar conta"

      fill_in "Nome", with: "Cartão XP"
      select "Cartão XP", from: "Formato de importação"
      click_on "Salvar"
      expect(page).to have_text("Conta criada")

      visit new_import_path
      select "Cartão XP", from: "Conta"
      attach_file "Arquivo", file_fixture("xp_card.pdf")
      click_on "Importar"
      expect(page).to have_current_path(%r{/imports/\d+})

      visit transactions_path(uncategorized: 1)
      within("tr", text: "CURSO EXEMPLO - Parcela 2/5") { click_on "Categorizar" }
      within("dialog") do
        select "Educação", from: "Categoria"
        click_on "Salvar"
      end
      expect(page).to have_no_css("tr", text: "CURSO EXEMPLO - Parcela 2/5")
    end

    visit report_path("2026-09")
    expect(page).to have_css("tbody tr", text: /\AEducação\s+R\$ 150,00\z/)

    visit report_path("2026-08")
    expect(page).to have_no_css("tbody tr", text: "Transferência")
  end
end
