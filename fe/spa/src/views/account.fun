import { AccountEvent, AccountFieldChanged, LoggedOut, SubmittedLogin, SubmittedRegister, SubmittedSettings } from "../messages.fun"
import { AppModel } from "../model.fun"
import { AppRoute } from "../routes.fun"
import { AppH, ErrorBanner } from "./shared.fun"

export LoginView = (h: AppH, model: AppModel) =>
  h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign in"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Register.href()).children("Need an account?")
          ),
          ErrorBanner(h, model),
          h.form.on("submit", AccountEvent(SubmittedLogin)).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("autocomplete", "email")
                .attr("required", "")
                .value(model.login.email)
                .on("input", (event) => AccountEvent(AccountFieldChanged("loginEmail", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "Password")
                .attr("autocomplete", "current-password")
                .attr("required", "")
                .value(model.login.password)
                .on("input", (event) => AccountEvent(AccountFieldChanged("loginPassword", event.value)))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Sign in")
          )
        )
      )
    )
  )

export RegisterView = (h: AppH, model: AppModel) =>
  h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign up"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Login.href()).children("Have an account?")
          ),
          ErrorBanner(h, model),
          h.form.on("submit", AccountEvent(SubmittedRegister)).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "username")
                .attr("type", "text")
                .attr("placeholder", "Username")
                .attr("autocomplete", "username")
                .attr("required", "")
                .value(model.register.username)
                .on("input", (event) => AccountEvent(AccountFieldChanged("registerUsername", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("autocomplete", "email")
                .attr("required", "")
                .value(model.register.email)
                .on("input", (event) => AccountEvent(AccountFieldChanged("registerEmail", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "Password")
                .attr("autocomplete", "new-password")
                .attr("required", "")
                .value(model.register.password)
                .on("input", (event) => AccountEvent(AccountFieldChanged("registerPassword", event.value)))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Sign up")
          )
        )
      )
    )
  )

export SettingsView = (h: AppH, model: AppModel) =>
  h.div.class("settings-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Your Settings"),
          ErrorBanner(h, model),
          h.form.on("submit", AccountEvent(SubmittedSettings)).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("name", "image")
                .attr("type", "text")
                .attr("placeholder", "URL of profile picture")
                .value(model.settings.image)
                .on("input", (event) => AccountEvent(AccountFieldChanged("settingsImage", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "username")
                .attr("type", "text")
                .attr("placeholder", "Username")
                .attr("required", "")
                .value(model.settings.username)
                .on("input", (event) => AccountEvent(AccountFieldChanged("settingsUsername", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.textarea
                .class("form-control form-control-lg")
                .attr("name", "bio")
                .attr("rows", "8")
                .attr("placeholder", "Short bio about you")
                .value(model.settings.bio)
                .on("input", (event) => AccountEvent(AccountFieldChanged("settingsBio", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("required", "")
                .value(model.settings.email)
                .on("input", (event) => AccountEvent(AccountFieldChanged("settingsEmail", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "New Password")
                .value(model.settings.password)
                .on("input", (event) => AccountEvent(AccountFieldChanged("settingsPassword", event.value)))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Update Settings")
          )
        )
      )
    ),
    h.hr,
    h.form.class("container page").on("submit", AccountEvent(LoggedOut)).children(
      h.button.class("btn btn-outline-danger").attr("type", "submit").children("Or click here to logout")
    )
  )
