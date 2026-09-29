class CategoriesController < ApplicationController
  before_action :set_category, only: %i[ edit update destroy ]

  def index
    @categories = Current.user.categories.top_level.ordered.includes(:subcategories).page(params[:page])
  end

  def new
    @category = Current.user.categories.new
  end

  def create
    @category = Current.user.categories.new(category_params.except(:parent_id))
    assign_parent(category_params[:parent_id])

    if @category.save
      redirect_to categories_path, notice: "Categoria criada"
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    @category.assign_attributes(category_params.except(:parent_id))
    assign_parent(category_params[:parent_id])

    if @category.save
      @category.subcategories.update_all(kind: @category.kind) if @category.saved_change_to_kind?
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
      params.expect(category: [ :name, :kind, :parent_id ])
    end

    def assign_parent(parent_id)
      @category.parent = parent_id.present? ? Current.user.categories.find(parent_id) : nil
    end
end
