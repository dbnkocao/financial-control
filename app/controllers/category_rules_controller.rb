class CategoryRulesController < ApplicationController
  before_action :set_rule, only: %i[ edit update destroy ]

  def index
    @rules = Current.user.category_rules.includes(:category).by_pattern.page(params[:page])
  end

  def create
    @categories = Category.grouped_for(Current.user)
    @creation = CategoryRuleCreation.new(Current.user, pattern: rule_params[:pattern], category: Current.user.categories.find(rule_params[:category_id]))

    if @creation.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to transactions_path(uncategorized: 1), notice: created_notice, status: :see_other }
      end
    else
      respond_to do |format|
        format.turbo_stream { render :create_failed, status: :unprocessable_content }
        format.html { render :new, status: :unprocessable_content }
      end
    end
  end

  def edit
    @categories = Category.grouped_for(Current.user)
  end

  def update
    if @rule.update(pattern: rule_params[:pattern], category: Current.user.categories.find(rule_params[:category_id]))
      redirect_to category_rules_path, notice: "Regra atualizada"
    else
      @categories = Category.grouped_for(Current.user)
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @rule.destroy!
    redirect_to category_rules_path, notice: "Regra apagada", status: :see_other
  end

  private
    def set_rule
      @rule = Current.user.category_rules.find(params[:id])
    end

    def rule_params
      params.expect(category_rule: [ :pattern, :category_id ])
    end

    def created_notice
      "Regra criada, #{@creation.categorized_count} transações categorizadas"
    end
    helper_method :created_notice
end
