# app/controllers/fast_passes_controller.rb
class FastPassesController < ApplicationController
  before_action :exigir_estudante

  def index
    carregar_sorteios
    selecionar_sorteio
    carregar_restaurantes
    selecionar_restaurante
    carregar_cotas
    carregar_janelas
    carregar_catracas
    carregar_inscricoes
  end

  def create
    FastPasses::CriarInscricaoService.new(
      current_usuario,
      params[:time_frame_id],
      params[:restaurante_id],
      params[:catraca_id],
      sorteio_id: params[:sorteio_id]
    ).call

    redirect_to student_fast_pass_path(
      sorteio_id: params[:sorteio_id],
      restaurante_id: params[:restaurante_id]
    ), notice: "Inscrição realizada. Aguarde o resultado do sorteio."

  rescue ArgumentError, ActiveRecord::RecordInvalid => erro
    redirect_to student_fast_pass_path(
      sorteio_id: params[:sorteio_id],
      restaurante_id: params[:restaurante_id]
    ), alert: erro.message
  end

  private

  def carregar_sorteios
    @sorteios = Sorteio
      .where("data >= ?", Date.current)
      .order(:data, :id)
  end

  def selecionar_sorteio
    @sorteio = if params[:sorteio_id].present?
      @sorteios.find(params[:sorteio_id])
    else
      @sorteios.where(status: "aberto").first || @sorteios.first
    end
  end

  def carregar_restaurantes
    restaurante_ids = @sorteio&.cotas&.keys || []

    @restaurantes = Restaurante
      .where(id: restaurante_ids)
      .order(:nome)
  end

  def selecionar_restaurante
    @restaurante = if params[:restaurante_id].present?
      @restaurantes.find(params[:restaurante_id])
    else
      @restaurantes.first
    end
  end

  def carregar_cotas
    @cotas = if @sorteio && @restaurante
      @sorteio.cotas_do_restaurante(@restaurante)
    else
      {}
    end
  end

  def carregar_janelas
    janela_ids = @cotas
      .select { |_, quantidade| quantidade.positive? }
      .keys

    @janelas = TimeFrame
      .includes(:turno)
      .where(id: janela_ids)
      .order(:inicio, :id)
  end

  def carregar_catracas
    @catracas = if @restaurante
      @restaurante.catracas
        .where(modo_acesso: "fastpass")
        .order(:id)
    else
      []
    end
  end

  def carregar_inscricoes
    @inscricoes = InscricaoFastpass
      .includes(:time_frame, :sorteio, catraca: :restaurante)
      .where(
        usuario_matricula: current_usuario.matricula,
        sorteio_id: @sorteio&.id
      )
      .order(:id)
  end

  def exigir_estudante
    return if current_usuario&.estudante?

    redirect_to login_path, alert: "Acesso restrito a estudantes."
  end
end

# AI: ChatGPT
# Asked to refactor the code