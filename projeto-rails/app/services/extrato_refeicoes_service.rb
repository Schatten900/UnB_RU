class ExtratoRefeicoesService
  FILTROS = %w[periodo mes_referencia evento restaurante_id metodo].freeze
  METODOS = %w[comum fastpass pix cartao_credito].freeze
  REFEICOES = {
    "cafe_da_manha" => %w[cafe_da_manha],
    "almoco" => %w[almoco],
    "jantar" => %w[jantar]
  }.freeze
  Resultado = Struct.new(:lancamentos, :resumo, :filtros, keyword_init: true)

  def self.call(usuario:, filtros: {}, agora: Time.current)
    raise ArgumentError, "Estudante não informado." unless usuario&.matricula.present?

    filtros = normalizar_filtros(filtros)
    agora = agora.in_time_zone("America/Sao_Paulo")
    acessos = usuario.historico_refeicoes.includes(catraca: :restaurante)
    recargas = usuario.extrato_recargas.concluida
    resumo = resumo_mensal(acessos, recargas, agora.beginning_of_month..agora)
    intervalo = intervalo_consulta(filtros, agora)
    refeicoes = filtrar_refeicoes(acessos, filtros, intervalo)
    creditos = filtrar_recargas(recargas, filtros, intervalo)

    Resultado.new(lancamentos: ordenar_lancamentos(refeicoes, creditos), resumo: resumo, filtros: filtros)
  end

  def self.lancamento_refeicao(acesso)
    {
      id: "acesso-#{acesso.id}", registro_id: acesso.id, data_hora: acesso.passagem_em,
      tipo: "refeicao", nome: acesso.turno.nome, turno_id: acesso.turno_id,
      restaurante_id: acesso.catraca.restaurante_id,
      local: "#{acesso.catraca.restaurante.nome} · Piso #{acesso.catraca.piso}",
      detalhe: "Catraca #{acesso.catraca_id} · #{acesso.status.humanize}",
      metodo: acesso.inscricao_fastpass_id ? "fastpass" : "comum",
      metodo_nome: acesso.inscricao_fastpass_id ? "FastPass" : "Comum",
      valor: acesso.valor_debitado
    }
  end

  def self.lancamento_recarga(recarga)
    {
      id: "recarga-#{recarga.id}", registro_id: recarga.id, data_hora: recarga.data_hora,
      tipo: "recarga", nome: "Recarga de Saldo",
      local: recarga.pix? ? "Pagamento via PIX" : "Pagamento via cartão",
      detalhe: "Recarga concluída", metodo: recarga.metodo,
      metodo_nome: recarga.pix? ? "PIX" : "Cartão de crédito", valor: recarga.valor
    }
  end

  def self.normalizar_filtros(filtros)
    dados = filtros.to_h.stringify_keys.slice(*FILTROS)
                  .transform_values { |valor| valor.to_s.strip }.compact_blank
    dados["periodo"] = dados["periodo"].presence_in(%w[30 mes todos]) || "30"
    validar_mes_referencia(dados["mes_referencia"]) if dados["mes_referencia"]
    validar_evento(dados["evento"]) if dados["evento"]
    validar_restaurante_e_metodo(dados["restaurante_id"], dados["metodo"])
    dados
  end

  class << self
    private

    def validar_mes_referencia(referencia)
      unless /\A\d{4}-(?:0[1-9]|1[0-2])\z/.match?(referencia)
        raise ArgumentError, "Mês inválido. Use AAAA-MM."
      end
      Date.strptime(referencia, "%Y-%m")
    end

    def validar_evento(evento)
      return if REFEICOES.key?(evento) || %w[recarga refeicao].include?(evento) || /\Aturno:[1-9]\d*\z/.match?(evento)

      raise ArgumentError, "Selecione uma refeição válida."
    end

    def validar_restaurante_e_metodo(restaurante_id, metodo)
      if restaurante_id && !/\A[1-9]\d*\z/.match?(restaurante_id)
        raise ArgumentError, "Selecione um restaurante válido."
      end
      raise ArgumentError, "Selecione um método válido." if metodo && !METODOS.include?(metodo)
    end

    def resumo_mensal(acessos, recargas, mes)
      refeicoes = acessos.where(passagem_em: mes)
      creditos = recargas.where(data_hora: mes)
      {
        gasto_mes: refeicoes.sum(:valor_debitado), refeicoes_mes: refeicoes.count,
        recarga_mes: creditos.sum(:valor), quantidade_recargas_mes: creditos.count
      }
    end

    def intervalo_consulta(filtros, agora)
      if filtros["mes_referencia"]
        mes = Date.strptime(filtros["mes_referencia"], "%Y-%m")
        return mes.in_time_zone(agora.time_zone)...mes.next_month.in_time_zone(agora.time_zone)
      end

      case filtros["periodo"]
      when "30" then (agora - 29.days).beginning_of_day..agora
      when "mes" then agora.beginning_of_month..agora
      end
    end

    def filtrar_refeicoes(acessos, filtros, intervalo)
      return acessos.none if filtros["evento"] == "recarga" || %w[pix cartao_credito].include?(filtros["metodo"])

      acessos = acessos.where(passagem_em: intervalo) if intervalo
      if filtros["restaurante_id"]
        acessos = acessos.joins(:catraca).where(catracas: { restaurante_id: filtros["restaurante_id"] })
      end
      acessos = filtrar_turno(acessos, filtros["evento"])
      case filtros["metodo"]
      when "comum" then acessos.where(inscricao_fastpass_id: nil)
      when "fastpass" then acessos.where.not(inscricao_fastpass_id: nil)
      else acessos
      end
    end

    def filtrar_turno(acessos, evento)
      if REFEICOES.key?(evento)
        nomes = REFEICOES.fetch(evento)
        turnos = Turno.all.select { |turno| nomes.include?(turno.nome.parameterize(separator: "_")) }
        acessos.where(turno_id: turnos.map(&:id))
      elsif evento&.start_with?("turno:")
        acessos.where(turno_id: evento.delete_prefix("turno:"))
      else
        acessos
      end
    end

    def filtrar_recargas(recargas, filtros, intervalo)
      return recargas.none if filtros["evento"] && filtros["evento"] != "recarga"
      return recargas.none if filtros["restaurante_id"] || %w[comum fastpass].include?(filtros["metodo"])

      recargas = recargas.where(data_hora: intervalo) if intervalo
      recargas = recargas.where(metodo: filtros["metodo"]) if filtros["metodo"]
      recargas
    end

    def ordenar_lancamentos(refeicoes, creditos)
      itens = refeicoes.map { |acesso| lancamento_refeicao(acesso) }
      itens.concat(creditos.map { |recarga| lancamento_recarga(recarga) })
      itens.sort_by! { |item| [item[:data_hora], item[:tipo], item[:registro_id]] }.reverse!
    end
  end
end
