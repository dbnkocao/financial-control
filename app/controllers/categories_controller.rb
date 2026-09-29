class CategoriesController < ApplicationController
  before_action :set_category, only: %i[ edit update destroy ]

  def index
    @categories = Current.user.categories.ordered.page(params[:page])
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

  def edit
  end

  def update
    if @category.update(category_params)
      redirect_to categories_path, notice: "Categoria atualizada"
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    CategoryRemoval.new(@category).remove
    redirect_to categories_path, notice: "Categoria apagada", status: :see_other
  end

  private
    def set_category
      @category = Current.user.categories.find(params[:id])
    end

    def category_params
      params.expect(category: [ :name, :kind ])
    end
end
