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
      assert_select "a[href=?][class=?]", new_category_path, ApplicationController.helpers.button_classes(:primary),
        text: "Nova categoria"
    end

    it "shows the empty state with the new category button when the user has no categories" do
      get categories_path

      assert_select "[data-component=empty-state]" do
        assert_select "*", text: /Nenhuma categoria cadastrada/
        assert_select "a[href=?]", new_category_path, text: "Nova categoria"
      end
      assert_select "table", count: 0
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

    it "lists each top-level category immediately followed by its own subcategories, both ordered" do
      food = create(:category, user: user, name: "Alimentação", kind: "expense")
      create(:category, user: user, name: "Restaurante", parent: food, kind: "expense")
      create(:category, user: user, name: "Mercado", parent: food, kind: "expense")
      create(:category, user: user, name: "Transporte", kind: "expense")

      get categories_path

      names = css_select("tbody tr").map { |row| row.css("td").first.text.strip }
      expect(names).to eq([ "Alimentação", "— Mercado", "— Restaurante", "Transporte" ])
    end

    it "prefixes the subcategory name with an em-dash and shows its own kind label" do
      food = create(:category, user: user, name: "Alimentação", kind: "expense")
      create(:category, user: user, name: "Mercado", parent: food, kind: "expense")

      get categories_path

      rows = css_select("tbody tr").map { |row| row.css("td").first(2).map { |cell| cell.text.strip } }
      expect(rows).to eq([ [ "Alimentação", "Despesa" ], [ "— Mercado", "Despesa" ] ])
    end

    it "paginates by top-level category, never splitting a parent from its own subcategories across pages" do
      19.times { |n| create(:category, user: user, name: format("Categoria %02d", n)) }
      food = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Farmácia", parent: food)
      create(:category, user: user, name: "Mercado", parent: food)
      create(:category, user: user, name: "Restaurante", parent: food)
      create(:category, user: user, name: "Transporte")

      get categories_path

      names = css_select("tbody tr").map { |row| row.css("td").first.text.strip }
      expect(names).to include("Alimentação", "— Farmácia", "— Mercado", "— Restaurante")
      expect(names).not_to include("Transporte")
      expect(names.count).to eq(23)

      get categories_path(page: 2)

      names_page_2 = css_select("tbody tr").map { |row| row.css("td").first.text.strip }
      expect(names_page_2).to eq([ "Transporte" ])
    end

    it "shows Editar and Apagar for a subcategory, with the same confirmation text as a childless category" do
      food = create(:category, user: user, name: "Alimentação")
      market = create(:category, user: user, name: "Mercado", parent: food)

      get categories_path

      assert_select "a[href=?][class=?]", edit_category_path(market), ApplicationController.helpers.button_classes(:secondary, icon: true), text: "Editar"
      assert_select "form[action=?][data-turbo-confirm=?] button[class=?]", category_path(market),
        "Apagar a categoria Mercado? As transações dela voltam para Sem categoria.",
        ApplicationController.helpers.button_classes(:danger, icon: true), text: "Apagar"
    end

    it "shows a cascade warning in the delete confirmation for a category that has subcategories" do
      food = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Mercado", parent: food)

      get categories_path

      assert_select "form[action=?][data-turbo-confirm=?] button[class=?]", category_path(food),
        "Apagar a categoria Alimentação? As subcategorias dela também são apagadas, e as transações de todas voltam para Sem categoria.",
        ApplicationController.helpers.button_classes(:danger, icon: true), text: "Apagar"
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

    it "saves the parent's kind and ignores the submitted kind when parent_id is given" do
      food = create(:category, user: user, name: "Alimentação", kind: "income")

      create_category(name: "Mercado", kind: "expense", parent_id: food.id)

      category = Category.last
      expect([ category.parent_id, category.kind ]).to eq([ food.id, "income" ])
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(categories_path)
    end

    it "creates a top-level category as today when parent_id is blank" do
      create_category(name: "Farmácia", kind: "expense", parent_id: "")

      expect(Category.last.parent_id).to be_nil
    end

    it "responds 404 when parent_id belongs to another user or does not exist" do
      other_users_category = create(:category, name: "Alimentação")

      expect { create_category(name: "Mercado", kind: "expense", parent_id: other_users_category.id) }
        .not_to change(Category, :count)
      expect(response).to have_http_status(:not_found)

      expect { create_category(name: "Mercado", kind: "expense", parent_id: 0) }
        .not_to change(Category, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "responds 422 when parent_id points to a subcategory" do
      food = create(:category, user: user, name: "Alimentação")
      market = create(:category, user: user, name: "Mercado", parent: food)

      expect { create_category(name: "Feira", kind: "expense", parent_id: market.id) }
        .not_to change(Category, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#parent_id_error"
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

    it "reparents to a valid top-level category, adopts its kind and redirects to the list" do
      food = create(:category, user: user, name: "Alimentação", kind: "income")
      category = create(:category, user: user, name: "Mercado", kind: "expense")

      patch category_path(category), params: { category: { parent_id: food.id } }

      expect(category.reload.slice(:parent_id, :kind)).to eq("parent_id" => food.id, "kind" => "income")
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(categories_path)
    end

    it "responds 422 when parent_id is the category itself" do
      category = create(:category, user: user, name: "Alimentação")

      patch category_path(category), params: { category: { parent_id: category.id } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#parent_id_error"
      expect(category.reload.parent_id).to be_nil
    end

    it "responds 422 when the category already has subcategories" do
      parent = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Mercado", parent: parent)
      other = create(:category, user: user, name: "Transporte")

      patch category_path(parent), params: { category: { parent_id: other.id } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#parent_id_error"
      expect(parent.reload.parent_id).to be_nil
    end

    it "responds 422 when parent_id points to a subcategory" do
      food = create(:category, user: user, name: "Alimentação")
      market = create(:category, user: user, name: "Mercado", parent: food)
      category = create(:category, user: user, name: "Farmácia")

      patch category_path(category), params: { category: { parent_id: market.id } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "#parent_id_error"
      expect(category.reload.parent_id).to be_nil
    end

    it "responds 404 when parent_id belongs to another user or does not exist" do
      category = create(:category, user: user, name: "Mercado")
      other_users_category = create(:category, name: "Alimentação")

      patch category_path(category), params: { category: { parent_id: other_users_category.id } }
      expect(response).to have_http_status(:not_found)
      expect(category.reload.parent_id).to be_nil

      patch category_path(category), params: { category: { parent_id: 0 } }
      expect(response).to have_http_status(:not_found)
      expect(category.reload.parent_id).to be_nil
    end

    it "cascades a kind change on a parent category to all its subcategories in the same request" do
      food = create(:category, user: user, name: "Alimentação", kind: "expense")
      market = create(:category, user: user, name: "Mercado", parent: food, kind: "expense")
      restaurant = create(:category, user: user, name: "Restaurante", parent: food, kind: "expense")

      patch category_path(food), params: { category: { kind: "income" } }

      expect(response).to have_http_status(:found)
      expect([ market.reload.kind, restaurant.reload.kind ]).to eq([ "income", "income" ])
    end
  end

  describe "GET /categories/new" do
    it "shows the parent category field listing only the user's top-level categories" do
      food = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Mercado", parent: food)
      create(:category, name: "Categoria de outra pessoa")

      get new_category_path

      expect(response).to have_http_status(:ok)
      assert_select "[data-component=field] [name=?]", "category[parent_id]"
      options = css_select("select[name='category[parent_id]'] option").map { |option| [ option.text, option["value"] ] }
      expect(options).to include([ "Alimentação", food.id.to_s ])
      expect(options.map(&:first)).not_to include("Mercado", "Categoria de outra pessoa")
    end
  end

  describe "GET /categories/:id/edit" do
    it "shows the form with name and kind, linked from the list" do
      category = create(:category, user: user)

      get categories_path
      assert_select "a[href=?][class=?]", edit_category_path(category), ApplicationController.helpers.button_classes(:secondary, icon: true), text: "Editar"

      get edit_category_path(category)
      expect(response).to have_http_status(:ok)
      assert_select "[data-component=field] [name=?]", "category[name]"
      assert_select "[data-component=field] [name=?]", "category[kind]"
      options = css_select("select[name='category[kind]'] option").map { |option| [ option.text, option["value"] ] }
      expect(options).to include([ "Despesa", "expense" ], [ "Transferência", "transfer" ], [ "Receita", "income" ])
    end

    it "shows the parent category field, excluding the category being edited, listing only top-level categories" do
      category = create(:category, user: user, name: "Farmácia")
      other_top_level = create(:category, user: user, name: "Alimentação")
      subcategory_of_other = create(:category, user: user, name: "Mercado", parent: other_top_level)

      get edit_category_path(category)

      options = css_select("select[name='category[parent_id]'] option").map { |option| [ option.text, option["value"] ] }
      expect(options).to include([ "Alimentação", other_top_level.id.to_s ])
      expect(options.map(&:first)).not_to include("Farmácia", subcategory_of_other.name)
    end

    it "responds 404 for another user's category" do
      get edit_category_path(create(:category))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE /categories/:id" do
    it "deletes the category and its rules and redirects to the list" do
      category = create(:category, user: user)
      create(:category_rule, category: category)

      expect { delete category_path(category) }
        .to change(Category, :count).by(-1).and change(CategoryRule, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(categories_path)
    end

    it "uncategorizes its rule and manual transactions instead of deleting them" do
      category = create(:category, user: user)
      import = create(:import, account: create(:account, user: user))
      rule_transaction = create(:transaction, import: import, account: import.account, category: category, category_source: "rule")
      manual_transaction = create(:transaction, import: import, account: import.account, category: category, category_source: "manual")

      expect { delete category_path(category) }.not_to change(Transaction, :count)

      expect(rule_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => nil, "category_source" => nil)
      expect(manual_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => nil, "category_source" => nil)
    end

    it "does not change transactions from another category" do
      category = create(:category, user: user)
      other_category = create(:category, user: user)
      import = create(:import, account: create(:account, user: user))
      other_transaction = create(:transaction, import: import, account: import.account, category: other_category, category_source: "manual")

      delete category_path(category)

      expect(other_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => other_category.id, "category_source" => "manual")
    end

    it "takes the 4 default rules along when deleting Transferência" do
      DefaultCategories.new.create_for(user)
      transfer = user.categories.find_by!(name: "Transferência")

      delete category_path(transfer)

      expect(user.category_rules.count).to eq(0)
      expect(user.categories.count).to eq(12)
    end

    it "asks for confirmation from the list before deleting" do
      category = create(:category, user: user, name: "Farmácia")

      get categories_path

      assert_select "form[action=?][data-turbo-confirm=?] button[class=?]", category_path(category),
        "Apagar a categoria Farmácia? As transações dela voltam para Sem categoria.",
        ApplicationController.helpers.button_classes(:danger, icon: true), text: "Apagar"
    end

    it "responds 404 for another user's category without deleting it or its rules" do
      category = create(:category)
      create(:category_rule, category: category)

      expect { delete category_path(category) }
        .to not_change(Category, :count).and not_change(CategoryRule, :count)

      expect(response).to have_http_status(:not_found)
    end

    it "deletes a parent category along with its subcategories" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)

      expect { delete category_path(parent) }.to change(Category, :count).by(-2)

      expect(Category.exists?(subcategory.id)).to be false
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(categories_path)
    end

    it "leaves the parent intact when deleting only a subcategory" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)

      expect { delete category_path(subcategory) }.to change(Category, :count).by(-1)

      expect(Category.exists?(parent.id)).to be true
    end
  end
end
