# app/controllers/relatorios_controller.rb (ou adicione ao controller existente)

class RelatoriosController < ApplicationController
  before_action :authenticate_usuario!
  before_action :exigir_administrador!

  def global
    @data_hoje = Date.current

    carregar_acessos_concluidos
    carregar_dados_basicos
    calcular_indicadores_globais
    carregar_estatisticas_restaurantes
    carregar_estatisticas_turnos
  end

  private

  def exigir_administrador!
    return if current_usuario&.administrador?

    redirect_to root_path, alert: "Acesso restrito a administradores."
  end

  def carregar_acessos_concluidos
    @acessos_concluidos = Acesso.where.not(passagem_em: nil)

    @data_inicio_operacao = @acessos_concluidos.minimum(:passagem_em)
  end

  def carregar_dados_basicos
    @restaurantes = Restaurante
      .includes(:catracas)
      .order(:nome)

    @turnos = Turno.order(:inicio)
  end

  def calcular_indicadores_globais
    @total_acessos = @acessos_concluidos.count

    @arrecadacao_global = @acessos_concluidos.sum(:valor_debitado)

    @total_fastpass = @acessos_concluidos
      .where.not(inscricao_fastpass_id: nil)
      .count

    @total_comum = @total_acessos - @total_fastpass

    @ticket_medio = if @total_acessos.positive?
      @arrecadacao_global / @total_acessos
    else
      0
    end

    @total_catracas = Catraca.count
  end

  def carregar_estatisticas_restaurantes
    dados = @acessos_concluidos
      .joins(:catraca)
      .group("catracas.restaurante_id")
      .pluck(
        "catracas.restaurante_id",
        Arel.sql("COUNT(acessos.id)"),
        Arel.sql("COUNT(acessos.inscricao_fastpass_id)"),
        Arel.sql("COALESCE(SUM(acessos.valor_debitado), 0)")
      )

    @estatisticas_restaurantes = dados.each_with_object({}) do |
      (restaurante_id, acessos, fastpass, arrecadacao), resultado
    |
      resultado[restaurante_id] = {
        acessos: acessos,
        fastpass: fastpass,
        arrecadacao: arrecadacao
      }
    end
  end

  def carregar_estatisticas_turnos
    dados = @acessos_concluidos
      .group(:turno_id)
      .pluck(
        :turno_id,
        Arel.sql("COUNT(acessos.id)"),
        Arel.sql("COALESCE(SUM(acessos.valor_debitado), 0)")
      )

    @estatisticas_turnos = dados.each_with_object({}) do |
      (turno_id, acessos, arrecadacao), resultado
    |
      resultado[turno_id] = {
        acessos: acessos,
        arrecadacao: arrecadacao
      }
    end
  end
end



#AI ChatGPT web
#Prompt and Strategy: provided pertinent files, asked help in natural language to integrate the relatorios part with the backend
# AI: ChatGPT
# Asked to refactor the code