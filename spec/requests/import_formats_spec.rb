require "rails_helper"

RSpec.describe "ImportFormats", type: :request do
  let(:user) { create(:user) }

  before { sign_in_as user }

  describe "GET /import_formats" do
    it "shows an empty list with the new format button" do
      get import_formats_path

      expect(response).to have_http_status(:ok)
      assert_select "a[href=?]", new_import_format_path, text: "Novo formato"
      assert_select "tbody tr", count: 0
    end

    it "lists only the user's formats ordered by name" do
      create(:import_format, :csv, user: user, name: "XP")
      create(:import_format, :csv, user: user, name: "Nubank")
      create(:import_format, :csv, name: "Formato de outra pessoa")

      get import_formats_path

      rows = css_select("tbody tr").map { |row| row.css("td").first.text.strip }
      expect(rows).to eq([ "Nubank", "XP" ])
    end

    it "shows the file type with its translated label" do
      create(:import_format, :csv, user: user, name: "Nubank")
      create(:import_format, :cartao_xp, user: user, name: "XP")

      get import_formats_path

      types = css_select("tbody tr").map { |row| row.css("td")[1].text.strip }
      expect(types).to eq([ "CSV", "PDF" ])
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get import_formats_path

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "POST /import_formats" do
    def create_format(params)
      post import_formats_path, params: { import_format: params }
    end

    let(:csv_attributes) do
      { name: "Banco Exemplo", file_type: "csv", csv_header: "Data,Valor,Descrição",
        date_column: "Data", amount_column: "Valor", description_column: "Descrição",
        date_format: "%d/%m/%Y", amount_format: "decimal_point", sign: "as_is" }
    end

    it "creates the format for the signed-in user and redirects to the list" do
      owner = create(:user)
      create(:user)
      sign_in_as owner

      expect { create_format(csv_attributes) }.to change(ImportFormat, :count).by(1)

      format = ImportFormat.last
      expect([ format.user, format.name ]).to eq([ owner, "Banco Exemplo" ])
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(import_formats_path)
    end

    it "responds 422 when the name is blank" do
      expect { create_format(csv_attributes.merge(name: "")) }.not_to change(ImportFormat, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when a pdf format is missing line_pattern" do
      attributes = { name: "Fatura Exemplo", file_type: "pdf", candidate_pattern: '\A\d{2}/\d{2}\s' }

      expect { create_format(attributes) }.not_to change(ImportFormat, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#line_pattern_error"
    end
  end

  describe "GET /import_formats/new" do
    it "shows translated labels, choices and hints in a wide card" do
      get new_import_format_path

      expect(response).to have_http_status(:ok)
      assert_select "[data-component=card].max-w-3xl"
      assert_select "label[for=import_format_file_type]", text: "Tipo de arquivo"
      assert_select "select[name=?] option", "import_format[file_type]", text: "CSV"
      assert_select "select[name=?] option[value=decimal_point]", "import_format[amount_format]", text: "Ponto decimal (1234.56)"
      assert_select "select[name=?] option[value=negate]", "import_format[sign]", text: "Inverter o sinal"
      assert_select "#name_hint", text: "Como o formato aparece ao escolher a conta."
      assert_select "input[name=?][aria-describedby=name_hint]", "import_format[name]"
      assert_select "legend", text: "Opções de leitura"
    end
  end

  describe "GET /import_formats/:id/edit" do
    it "shows the format fields" do
      format = create(:import_format, :csv, user: user)

      get edit_import_format_path(format)

      expect(response).to have_http_status(:ok)
      assert_select "[name=?]", "import_format[name]"
    end

    it "responds 404 for another user's format" do
      format = create(:import_format, :csv)

      get edit_import_format_path(format)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH /import_formats/:id" do
    it "renames the format and redirects to the list" do
      format = create(:import_format, :csv, user: user, name: "Antigo")

      patch import_format_path(format), params: { import_format: { name: "Novo" } }

      expect(format.reload.name).to eq("Novo")
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(import_formats_path)
    end

    it "responds 422 when the name is blank" do
      format = create(:import_format, :csv, user: user, name: "Nome")

      patch import_format_path(format), params: { import_format: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
      expect(format.reload.name).to eq("Nome")
    end

    it "responds 404 for another user's format without changing it" do
      format = create(:import_format, :csv, name: "Nome")

      patch import_format_path(format), params: { import_format: { name: "Invadido" } }

      expect(response).to have_http_status(:not_found)
      expect(format.reload.name).to eq("Nome")
    end
  end

  describe "DELETE /import_formats/:id" do
    it "deletes a format used by no account and redirects to the list" do
      format = create(:import_format, :csv, user: user)

      expect { delete import_format_path(format) }.to change(ImportFormat, :count).by(-1)

      expect(ImportFormat.exists?(format.id)).to be(false)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(import_formats_path)
    end

    it "refuses to delete a format used by an account" do
      format = create(:import_format, :csv, user: user)
      create(:account, user: user, import_format: format)

      expect { delete import_format_path(format) }.not_to change(ImportFormat, :count)

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Formato usado por 1 contas")
    end

    it "responds 404 for another user's format without deleting it" do
      format = create(:import_format, :csv)

      expect { delete import_format_path(format) }.not_to change(ImportFormat, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /import_formats/:id/preview" do
    it "shows the rows extracted from a recognized sample file, without creating anything" do
      format = create(:import_format, :conta_nubank, user: user)

      expect {
        post preview_import_format_path(format), params: { file: fixture_file_upload("nubank_checking.csv", "text/csv") }
      }.not_to change(Import, :count)

      expect(response).to have_http_status(:ok)
      expect(Transaction.count).to eq(0)
      assert_select "table td", text: "Pagamento de fatura"
    end

    it "responds 422 when the sample file is not recognized" do
      format = create(:import_format, :conta_nubank, user: user)

      post preview_import_format_path(format), params: { file: fixture_file_upload("xp_card.pdf", "application/pdf") }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "[role=alert]", text: /Arquivo não reconhecido como Conta Nubank/
    end

    it "responds 422 with the same message as a real import when no file is sent" do
      format = create(:import_format, :conta_nubank, user: user)

      post preview_import_format_path(format), params: {}

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "[role=alert]", text: "Selecione um arquivo"
    end

    it "responds 404 for another user's format" do
      format = create(:import_format, :conta_nubank)

      post preview_import_format_path(format), params: { file: fixture_file_upload("nubank_checking.csv", "text/csv") }

      expect(response).to have_http_status(:not_found)
    end
  end
end
