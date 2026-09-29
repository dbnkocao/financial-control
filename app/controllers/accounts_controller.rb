class AccountsController < ApplicationController
  before_action :set_account, only: %i[ edit update destroy ]

  def index
    @accounts = Current.user.accounts.includes(:import_format).alphabetically.page(params[:page])
  end

  def new
    @account = Current.user.accounts.new
  end

  def create
    @account = Current.user.accounts.new(account_params.except(:import_format_id))

    if account_params[:import_format_id].present?
      @account.import_format = Current.user.import_formats.find(account_params[:import_format_id])
    end

    if @account.save
      redirect_to accounts_path, notice: "Conta criada"
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @account.update(params.expect(account: [ :name ]))
      redirect_to accounts_path, notice: "Conta atualizada"
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @account.destroy!
    redirect_to accounts_path, notice: "Conta apagada", status: :see_other
  end

  private
    def set_account
      @account = Current.user.accounts.find(params[:id])
    end

    def account_params
      params.expect(account: [ :name, :import_format_id ])
    end
end
