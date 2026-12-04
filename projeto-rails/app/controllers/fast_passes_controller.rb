# app/controllers/fast_passes_controller.rb
class FastPassesController < ApplicationController
  before_action :exigir_estudante

  def index
    carregar_sorteio
    carregar_restaurante
    carregar_vagas
    @inscricoes = InscricaoFastpass.includes(:time_frame, :sorteio, catraca: :restaurante)
                                   .where(usuario_matricula: current_usuario.matricula, sorteio_id: @sorteio&.id).order(:id)
  end

  def create
    FastPasses::CriarInscricaoService.new(current_usuario, params[:time_frame_id],
                                          params[:restaurante_id], params[:catraca_id], sorteio_id: params[:sorteio_id]).call
    redirect_to caminho_inscricao,
                notice: 'Inscrição realizada. Aguarde o resultado do sorteio.'
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_to caminho_inscricao, alert: e.message
  end

  private

  def exigir_estudante
    return if current_usuario&.estudante?

    redirect_to login_path, alert: 'Acesso restrito a estudantes.'
  end

  def carregar_sorteio
    @sorteios = Sorteio.where('data >= ?', Date.current).order(:data, :id)
    @sorteio = if params[:sorteio_id].present?
                 @sorteios.find(params[:sorteio_id])
               else
                 @sorteios.where(status: 'aberto').first || @sorteios.first
               end
  end

  def carregar_restaurante
    @restaurantes = Restaurante.where(id: @sorteio&.cotas&.keys || []).order(:nome)
    @restaurante = if params[:restaurante_id].present?
                     @restaurantes.find(params[:restaurante_id])
                   else
                     @restaurantes.first
                   end
  end

  def carregar_vagas
    @cotas = @sorteio && @restaurante ? @sorteio.cotas_do_restaurante(@restaurante) : {}
    @janelas = TimeFrame.includes(:turno).where(id: @cotas.select do |_, quantidade|
      quantidade.positive?
    end.keys).order(:inicio, :id)
    @catracas = @restaurante ? @restaurante.catracas.where(modo_acesso: 'fastpass').order(:id) : []
  end

  def caminho_inscricao
    student_fast_pass_path(sorteio_id: params[:sorteio_id], restaurante_id: params[:restaurante_id])
  end
end
