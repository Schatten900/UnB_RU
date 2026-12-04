# Shared steps used by multiple Portuguese-language feature files.
# Keep each shared step definition in this file only once.

Dado('que estou autenticado como funcionário {string}') do |staff_id|
  @staff_id = staff_id
  @current_user = { id: staff_id, role: :staff }
end

Quando('eu clico em {string}') do |button_text|
  case button_text
  when 'Exportar Relatório'
    if @current_user[:role] == :general_administrator
      @report_generated = true
      @pdf_downloaded = true
      @error_message = nil
    else
      @report_generated = false
      @pdf_downloaded = false
      @error_message = 'Você não tem permissões para esta funcionalidade'
    end
  when 'Configurar Horário de Turno'
    if @current_user[:role] == :administrator
      @page = :shift_time_configurations
      @error_message = nil
      @configurations_modifiable = true
    else
      @error_message = 'Você não tem permissões para esta funcionalidade'
      @configurations_modifiable = false
    end
  else
    raise ArgumentError, "Ação de clique sem implementação: #{button_text.inspect}"
  end
end

Então('eu devo ver uma mensagem de erro {string}') do |expected_message|
  expect(@error_message).to eq(expected_message)
end
# AI: CHATGPT
# PROMPT: Gave all step.rb and .features, asked to remove ambiguities on Cucumber
