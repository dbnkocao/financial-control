class ImportsController < ApplicationController
  before_action :set_import, only: %i[ show destroy ]

  def index
    @imports = Current.user.imports.includes(:account).newest_first.page(params[:page])
  end

  def new
    @accounts = Current.user.accounts.alphabetically
    @import = Import.new
  end

  def create
    account = Current.user.accounts.find(import_params[:account_id])
    @import = Current.user.imports.new(account:, file: import_params[:file])

    if @import.save
      ImportJob.perform_later(@import)
      redirect_to @import, notice: "Importação recebida. Ela será processada em segundo plano."
    else
      @accounts = Current.user.accounts.alphabetically
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def destroy
    if @import.deletable?
      @import.destroy!
      redirect_to imports_path, notice: "Importação apagada", status: :see_other
    else
      redirect_to @import, alert: "Aguarde o processamento terminar", status: :see_other
    end
  end

  private
    def set_import
      @import = Current.user.imports.find(params[:id])
    end

    def import_params
      params.expect(import: [ :account_id, :file ])
    end
end
