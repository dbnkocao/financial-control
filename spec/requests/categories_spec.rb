require "rails_helper"

RSpec.describe "Categories", type: :request do
  let(:user) { create(:user) }

  before { sign_in_as user }

  describe "GET /categories" do
    it "lists only the user's categories grouped by kind and sorted by name, with the kind label" do
      create(:category, user: user, name: "Receita", kind: "income")
      create(:category, user: user, name: "Transferência", kind: "transfer")
      create(:category, user: user, name: "Mercado", kind: "expense")
      create(:category, user: user, name: "Alimentação fora", kind: "expense")
      create(:category, name: "Categoria de outra pessoa")

      get categories_path

      rows = css_select("tbody tr").map { |row| row.css("td").first(2).map { |cell| cell.text.strip } }
      expect(rows).to eq([
        [ "Alimentação fora", "Despesa" ],
        [ "Mercado", "Despesa" ],
        [ "Transferência", "Transferência" ],
        [ "Receita", "Receita" ]
      ])
    end

    it "marks the categories link as the current page" do
      get categories_path

      assert_select "nav a[href=?][aria-current=page]", categories_path, text: "Categorias"
    end

    it "redirects a visitor without a session to the login page" do
      delete session_path

      get categories_path

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "POST /categories" do
    def create_category(params)
      post categories_path, params: { category: params }
    end

    it "creates the category for the signed-in user and redirects to the list" do
      owner = create(:user)
      create(:user)
      sign_in_as owner

      expect { create_category(name: "Farmácia", kind: "expense") }.to change(Category, :count).by(1)

      category = Category.last
      expect([ category.user, category.name, category.kind ]).to eq([ owner, "Farmácia", "expense" ])
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(categories_path)
    end

    it "responds 422 when the user already has a category with that name" do
      create(:category, user: user, name: "Mercado")

      expect { create_category(name: "mercado", kind: "expense") }.not_to change(Category, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when the name is blank" do
      expect { create_category(name: "", kind: "expense") }.not_to change(Category, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
    end

    it "responds 422 when the kind is not expense, transfer or income" do
      expect { create_category(name: "Poupança", kind: "poupanca") }.not_to change(Category, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#kind_error"
    end
  end

  describe "PATCH /categories/:id" do
    it "saves the new name and kind and redirects to the list" do
      category = create(:category, user: user, name: "Farmácia", kind: "expense")

      patch category_path(category), params: { category: { name: "Remédios", kind: "transfer" } }

      expect(category.reload.slice(:name, :kind)).to eq("name" => "Remédios", "kind" => "transfer")
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(categories_path)
    end

    it "responds 422 when the name is blank" do
      category = create(:category, user: user, name: "Farmácia")

      patch category_path(category), params: { category: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#name_error"
      expect(category.reload.name).to eq("Farmácia")
    end

    it "responds 404 for another user's category without changing it" do
      category = create(:category, name: "Farmácia", kind: "expense")

      patch category_path(category), params: { category: { name: "Invadida", kind: "income" } }

      expect(response).to have_http_status(:not_found)
      expect(category.reload.slice(:name, :kind)).to eq("name" => "Farmácia", "kind" => "expense")
    end
  end

  describe "GET /categories/:id/edit" do
    it "shows the form with name and kind, linked from the list" do
      category = create(:category, user: user)

      get categories_path
      assert_select "a[href=?][class=?]", edit_category_path(category), ApplicationController.helpers.button_classes(:secondary), text: "Editar"

      get edit_category_path(category)
      expect(response).to have_http_status(:ok)
      assert_select "[data-component=field] [name=?]", "category[name]"
      assert_select "[data-component=field] [name=?]", "category[kind]"
    end

    it "responds 404 for another user's category" do
      get edit_category_path(create(:category))

      expect(response).to have_http_status(:not_found)
    end
  end
end
