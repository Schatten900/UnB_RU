# app/controllers/relatorios_controller.rb (ou adicione ao controller existente)

class RelatoriosController < ApplicationController
  before_action :authenticate_usuario!
  before_action :exigir_administrador!

  def global
    carregar_contexto
    carregar_indicadores
    carregar_estatisticas_restaurantes
    carregar_estatisticas_turnos
  end

  private

  def carregar_contexto
    @data_hoje = Date.current

    # Todos os acessos efetivamente realizados desde o início da operação.
    @acessos_concluidos = Acesso.where.not(passagem_em: nil)

    @data_inicio_operacao = @acessos_concluidos.minimum(:passagem_em)

    @restaurantes = Restaurante.includes(:catracas).order(:nome)
    @turnos = Turno.order(:inicio)
  end

  def carregar_indicadores
    # Indicadores globais de todo o período.
    @total_acessos = @acessos_concluidos.count

    @arrecadacao_global = @acessos_concluidos.sum(:valor_debitado)

    carregar_modalidades

    @ticket_medio = @total_acessos.positive? ? @arrecadacao_global / @total_acessos : 0
    @total_catracas = Catraca.count
  end

  def carregar_modalidades
    # FastPass é identificado pela inscrição vinculada ao acesso.
    @total_fastpass = @acessos_concluidos
                      .where.not(inscricao_fastpass_id: nil)
                      .count

    @total_comum = @total_acessos - @total_fastpass
  end

  def carregar_estatisticas_restaurantes
    # Consolidação por restaurante.
    @estatisticas_restaurantes = {}

    dados_restaurantes = @acessos_concluidos
                         .joins(:catraca)
                         .group('catracas.restaurante_id')
                         .pluck(
                           'catracas.restaurante_id',
                           Arel.sql('COUNT(acessos.id)'),
                           Arel.sql('COUNT(acessos.inscricao_fastpass_id)'),
                           Arel.sql('COALESCE(SUM(acessos.valor_debitado), 0)')
                         )

    dados_restaurantes.each do |restaurante_id, acessos, fastpass, arrecadacao|
      @estatisticas_restaurantes[restaurante_id] = {
        acessos: acessos,
        fastpass: fastpass,
        arrecadacao: arrecadacao
      }
    end
  end

  def carregar_estatisticas_turnos
    # Consolidação por turno.
    @estatisticas_turnos = {}

    dados_turnos = @acessos_concluidos
                   .group(:turno_id)
                   .pluck(
                     :turno_id,
                     Arel.sql('COUNT(acessos.id)'),
                     Arel.sql('COALESCE(SUM(acessos.valor_debitado), 0)')
                   )

    dados_turnos.each do |turno_id, acessos, arrecadacao|
      @estatisticas_turnos[turno_id] = {
        acessos: acessos,
        arrecadacao: arrecadacao
      }
    end
  end

  def exigir_administrador!
    return if current_usuario&.administrador?

    redirect_to root_path, alert: 'Acesso restrito a administradores.'
  end
end

# AI ChatGPT web
# Prompt and Strategy: provided pertinent files, asked help in natural language to integrate the relatorios part with the backend
