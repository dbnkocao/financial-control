require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#page_title" do
    it "is the app name when the page sets no title" do
      expect(helper.page_title).to eq("Controle de Gastos")
    end

    it "suffixes the page title with the app name" do
      helper.content_for(:title, "Contas")

      expect(helper.page_title).to eq("Contas · Controle de Gastos")
    end
  end
end
