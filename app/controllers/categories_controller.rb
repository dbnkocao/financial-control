class CategoriesController < ApplicationController
  def index
    @categories = Current.user.categories.ordered
  end

  def new
    @category = Current.user.categories.new
  end

  def create
    @category = Current.user.categories.new(category_params)

    if @category.save
      redirect_to categories_path, notice: "Categoria criada"
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def category_params
      params.expect(category: [ :name, :kind ])
    end
end
