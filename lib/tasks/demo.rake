# Fills a user's accounts with made-up monthly statements, imported through the same
# Imports::Process path as an uploaded file. Development data only.
class DemoTransactions
  FILENAME_PREFIX = "demo-"
  PER_MONTH = 10..20
  STATEMENT_DUE_DAY = 9
  UNCATEGORIZED_SHARE = 0.15

  Entry = Data.define(:occurred_on, :description, :category, :amount_cents)
  Purchase = Data.define(:description, :category, :cents)

  PURCHASES = [
    Purchase.new("Supermercado Exemplo", "Mercado", 80_00..450_00),
    Purchase.new("Atacado Modelo", "Mercado", 150_00..600_00),
    Purchase.new("Padaria Modelo", "Alimentação fora", 10_00..40_00),
    Purchase.new("Restaurante Exemplo", "Alimentação fora", 40_00..180_00),
    Purchase.new("Uber Exemplo", "Transporte", 12_00..60_00),
    Purchase.new("Posto Modelo", "Transporte", 120_00..300_00),
    Purchase.new("Farmácia Exemplo", "Saúde", 20_00..150_00),
    Purchase.new("Streaming Exemplo", "Assinaturas", 39_90..39_90),
    Purchase.new("Loja Exemplo", "Compras", 50_00..400_00),
    Purchase.new("Cinema Modelo", "Lazer", 30_00..90_00),
    Purchase.new("Livraria Exemplo", "Educação", 40_00..160_00),
    Purchase.new("Pet Shop Modelo", "Pets", 40_00..200_00),
    Purchase.new("Servico Digital", "Outros", 10_00..80_00)
  ].freeze

  SALARY = Purchase.new("Transferência recebida pelo Pix - EMPRESA EXEMPLO LTDA", "Receita", 6_000_00..9_000_00)
  RENT = Purchase.new("Transferência enviada pelo Pix - IMOBILIARIA MODELO", "Moradia", 1_800_00..1_800_00)
  # Matches a default transfer rule, so the import itself categorizes it.
  BILL_PAYMENT = Purchase.new("Pagamento de fatura", "Transferência", 1_500_00..4_000_00)

  def initialize(user, random: Random.new)
    @user = user
    @random = random
  end

  def generate(months:)
    raise ArgumentError, "months must be positive, got #{months}" unless months.positive?

    user.accounts.includes(:import_format).find_each do |account|
      remove_previous(account)
      months_back(months).each { |month| import_month(account, month) }
    end
  end

  private
    attr_reader :user, :random

    def remove_previous(account)
      account.imports.joins(file_attachment: :blob)
        .where("active_storage_blobs.filename LIKE ?", "#{FILENAME_PREFIX}%")
        .find_each(&:destroy!)
    end

    def months_back(count)
      current = Date.current.beginning_of_month
      (count - 1).downto(0).map { |back| current << back }
    end

    def import_month(account, month)
      entries = entries_for(account, month)
      import = account.imports.new(user: account.user)
      import.file.attach(io: StringIO.new(csv_for(entries)), filename: "#{FILENAME_PREFIX}#{month.strftime("%Y-%m")}.csv", content_type: "text/csv")
      import.save!

      Imports::Process.new(import, importer: ->(_path) { result_for(account, month, entries) }).call
      categorize(import, entries)
    end

    def entries_for(account, month)
      count = random.rand(PER_MONTH)

      if account.import_format.csv?
        fixed = [ SALARY, RENT, BILL_PAYMENT ].map { |purchase| entry(purchase, month) }
        fixed + Array.new(count - fixed.size) { entry(pix(PURCHASES.sample(random:)), month) }
      else
        Array.new(count) { entry(PURCHASES.sample(random:), month) }
      end
    end

    def pix(purchase)
      purchase.with(description: "Transferência enviada pelo Pix - #{purchase.description.upcase}")
    end

    def entry(purchase, month)
      cents = random.rand(purchase.cents)
      amount_cents = purchase == SALARY ? cents : -cents

      Entry.new(occurred_on: day_in(month), description: purchase.description, category: purchase.category, amount_cents:)
    end

    def day_in(month)
      last_day = month == Date.current.beginning_of_month ? Date.current.day : month.end_of_month.day
      month.change(day: random.rand(1..last_day))
    end

    def csv_for(entries)
      CSV.generate do |csv|
        csv << %w[Data Valor Descrição]
        entries.each { |entry| csv << [ entry.occurred_on.strftime("%d/%m/%Y"), format("%.2f", entry.amount_cents / 100.0), entry.description ] }
      end
    end

    def result_for(account, month, entries)
      checking = account.import_format.csv?
      rows = entries.map do |entry|
        Importers::Row.new(
          occurred_on: entry.occurred_on, description: entry.description, amount_cents: entry.amount_cents,
          reference_month: month, external_id: checking ? SecureRandom.uuid : nil
        )
      end
      statement_due_on = checking ? nil : month.next_month.change(day: STATEMENT_DUE_DAY)

      Importers::Result.new(rows:, statement_due_on:, printed_total_cents: nil, parsed_total_cents: nil)
    end

    def categorize(import, entries)
      category_names = entries.to_h { |entry| [ entry.description, entry.category ] }

      import.transactions.uncategorized.each do |transaction|
        next if random.rand < UNCATEGORIZED_SHARE

        transaction.categorize_manually(categories.fetch(category_names.fetch(transaction.description)))
      end
    end

    def categories
      @categories ||= user.categories.index_by(&:name)
    end
end

namespace :demo do
  desc "Replace the demo user's generated statements with MONTHS months of fake transactions (default 12)"
  task :transactions, [ :months ] => :environment do |_task, args|
    abort "demo:transactions only runs in development" unless Rails.env.development?

    Rails.application.load_seed
    user = User.find_by!(email_address: "demo@example.com")
    months = Integer(args.fetch(:months, 12))

    DemoTransactions.new(user).generate(months:)
    puts "#{user.accounts.count} contas, #{months} meses: #{Transaction.where(account: user.accounts).count} transações"
  end
end
