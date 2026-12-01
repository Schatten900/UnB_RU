#cadastros_controller.rb
module Api
  class CadastrosController < ApplicationController
    def create
      matricula = params[:matricula].to_s

      return matricula_invalida unless matricula_valida?(matricula)

      usuario = construir_usuario(matricula)

      return cadastro_criado(usuario) if usuario.save

      render json: {
        erros: usuario.errors.full_messages
      }, status: :unprocessable_entity
    end

    private

    def matricula_valida?(matricula)
      matricula.match?(/\A\d{9}\z/)
    end

    def matricula_invalida
      render json: {
        erro: "Você deve fornecer um número de estudante válido"
      }, status: :unprocessable_entity
    end

    def construir_usuario(matricula)
      Usuario.new(
        matricula: matricula,
        nome: params[:nome],
        senha: params[:senha],
        perfil: "estudante",
        saldo: 0
      )
    end

    def cadastro_criado(usuario)
      reset_session
      session[:usuario_matricula] = usuario.matricula

      render json: {
        mensagem: "Conta criada com sucesso",
        usuario: {
          matricula: usuario.matricula,
          nome: usuario.nome,
          perfil: usuario.perfil,
          saldo: usuario.saldo
        }
      }, status: :created
    end
  end
end

# Refactoed by CHATGPT web, asked to
