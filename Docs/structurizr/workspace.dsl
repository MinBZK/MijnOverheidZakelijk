workspace "Mijn Overheid Zakelijk" "Het model voor Mijn Overheid Zakelijk" {
    !docs docs
    !adrs decisions
    model {
        zakelijkeGebruiker = person "Zakelijke Gebruiker" ""
        DVMedewerker = person "Medewerker bij een Dienstverlener" ""

        group "KVK" {
            KvkHandelsregister = softwareSystem "Handelsregister" "De handelsregister api bij de KVK, bevat informatie over organisaties" "Existing System"
            KvkMijnOrganisaties = softwareSystem "Organisatiesregister" "Organisatieregister api bij de kvk, vertaalt bsn naar kvk's" "Existing System"
        }

        group "DI" {
            DV = softwareSystem "Dienstverlener" "Vakapplicatie (mockup) van een organisatie voor uitwerking van de twee regie-modellen"  {
                DVOmcService = container "Output management component" "Routeren van de output van processen naar de juiste kanalen" ""
                DVService = container "Dienstverlener Service" "Een vakapplicatie of service bij een DV die processen start waarbij notificaties verstuurd moeten worden" "" {
                }
                group "Datastores" {
                    DVOMCDatabase = container "Output management component Database" "Bevat status & geschiedenis van contactmomenten" "PostgreSQL" "Database"
                    DVProfielStorage = container "Profiel-opslag" "Eigen contactgegevens en -voorkeuren van de dienstverlener" "" "Database"
                }
            }
        }

        group "Logius" {
            Berichtenbox = softwareSystem "BBO" "De Berichtenbox voor Burgers en Ondernemers" "Existing System"
            NotificatieService = softwareSystem "Notificatiedienst" "Versturen van notificaties" {
                !docs notificatiedocs
                NMC = container "Notificatie Management Component" "Voert de notificatielevenscyclus uit als state machine met eventlog in PostgreSQL (ADR 0024)" "Quarkus" "MOZa" {
                    // Koppelvlakken naar de dienstverlener
                    Toegangscontrole = component "Toegangscontrole" "Toetst het FSC-toegangstoken en zoekt de dienstverlener op bij het OIN" "JAX-RS-filter, Fsc-Authorization" "MOZa"
                    CentraleNotificatieController = component "Centrale-notificatie-controller" "Aanname op identificerend nummer (centrale regie); 202 na opslag in één transactie; quotum per DV" "REST over FSC" "MOZa"
                    DecentraleNotificatieController = component "Decentrale-notificatie-controller" "Aanname met e-mailadres (decentrale regie); 202 na opslag in één transactie; quotum per DV" "REST over FSC" "MOZa"
                    NotificatiestatusFeed = component "Notificatiestatus-feed" "Cursorfeed van CloudEvents per DV over het eventlog; de DV bevestigt met de cursor" "REST over FSC, CloudEvents (NL GOV)" "MOZa"
                    NotificatieStatusController = component "Notificatiestatus-controller" "Nog te bouwen: status van één notificatie opvragen, zoeken op dvRef en annuleren" "REST over FSC" "MOZa, Nog te bouwen"
                    Contactherstel = component "Contactherstel" "Nog te bouwen: herstelt het contact na een onbezorgbare notificatie. Er is een concept-contract; elke operatie antwoordt 501" "REST over FSC" "MOZa, Nog te bouwen"
                    // Inkomende events: eerst opslaan, dan bevestigen, daarna verwerken
                    AfleverstatusCallback = component "Afleverstatus-callback" "Ontvangt NotifyNL delivery receipts: valideert, slaat op als taak en antwoordt 204" "REST, bereikbaar vanaf internet, bearer-token" "MOZa"
                    // Levenscyclus
                    Statusbeheer = component "Statusbeheer" "Enige schrijver van de notificatiestatus: vergrendelt de rij, toetst de overgang en schrijft het event" "Java, PL/pgSQL-trigger" "MOZa"
                    Verzendverwerker = component "Verzendverwerker" "Stateless workers die taken claimen (SKIP LOCKED, verzendbudget) en per taaksoort uitvoeren" "Java, SQL" "MOZa"
                    AfleverstatusNavraag = component "Afleverstatus-navraag" "Vraagt bij NotifyNL de status op van een poging zonder receipt; 404 geeft bezorgstatus-onbekend" "Java" "MOZa"
                    NotificatiestatusWebhook = component "Notificatiestatus-webhook" "Terugkoppeltaak per DV: levert events op de webhook vanaf een eigen leverpositie; publiceert de publieke sleutel (JWKS)" "webhook, CloudEvents (NL GOV), bearer-JWT met aud" "MOZa"
                    // Adapters
                    ProfielAdapter = component "Profielservice-adapter" "Haalt het e-mailadres op binnen de verzendtaak (wordt niet opgeslagen). Een e-mailadres ongeldig melden is nog te bouwen" "REST" "MOZa"
                    Dienstverlenerregister = component "Dienstverlenerregister" "Koppelt het OIN aan de dienstverlener; quotum, webhook en maximale cursorleeftijd per DV" "Java" "MOZa"
                    Sleutelbeheer = component "Sleutelbeheer" "Sleutel per notificatie, gewrapt met de KEK; het wissen van de sleutel maakt de gegevens onleesbaar" "Java, AES-256-GCM" "MOZa"
                    Verzendadapter = component "Verzendadapter" "Verstuurt via NotifyNL (template, personalisation, reference = poging), zoekt op reference en vraagt de status op" "REST, bearer-JWT" "MOZa"
                }
                NotifyNL = container "NotifyNL" "Verstuurt template-berichten, meldt afleverstatus terug"
                notificatiedatabase = container "notificatiedatabase" "dienstverlener, notificatie, poging, taak, verzendbudget, event (eventlog), bevestiging, webhookpositie" "PostgreSQL" "Database, MOZa"
            }
        }

        group "MOZA" {
            MOZA = softwareSystem "Mijn Overheid Zakelijk" "De Mijn Overheid omgeving voor zakelijke gebruikers" {
                MozFE = container "MOZA Frontend" "Portaal voor de NextJS applicatie" "React" "Front-End"
                MozBE = container "MOZA Backend" "Webapplicatie waar een zakelijke gebruiker zijn contactvoorkeuren kan beheren" "NextJS"
            }
            ProfielService = softwareSystem "Profiel Service" "Bevat contactvoorkeuren en contactgegevens van een identificeerbaar persoon"  {
                !docs profielservicedocs
                ProfielServiceBackend = container "Profiel Service" "Bevat contactvoorkeuren en contactgegevens van een identificeerbaar persoon" "Quarkus"
                profielServiceDatabase = container "Profiel service Database" "Bevat basis profielinformatie over ondernemingen" "PostgreSQL" "Database"
            }
            IAM = softwareSystem "IAM Gateway" "Identity Provider / Broker en Access Management System (Keycloak)" "Shared System" {
                !docs iamdocs
                iamService = container "IAM Service" "Service inclusief management portaal voor IAM" "Keycloak" "Front-End"
                iamDatabase = container "IAM Database" "Bevat de authenticatie en autorisatie gegevens" "PostgreSQL" "Database"
            }
            VerificatieService = softwareSystem "Verificatie Service" "Verifieert gebruikers email" {
                !docs verificatieservicedocs
                VerificatieServiceBackend = container "Verificatie Service" "Verantwoordelijk voor het verwerken voor verificatie verzoeken" "Quarkus"
                VerifiecatieServiceDatabase = container "Verificatie Service Database" "Bevat de verificatie gegevens" "PostgreSQL" "Database"
            }
        }

        Sleutelvoorziening = softwareSystem "Sleutelvoorziening" "Bewaart de KEK en de pepper van het NMC. De koppeling is nog te bouwen; het NMC leest ze nu uit omgevingsvariabelen" "Existing System, Nog te bouwen"
        FSCManager = softwareSystem "FSC Manager" "Geeft de FSC-toegangstokens uit en publiceert de publieke sleutels daarvan (JWKS)" "Existing System"
        LDV = softwareSystem "Logboek Dataverwerkingen" "Verwerkingslog van MOZa (ClickHouse), gevuld via de LDV-wrapper" "Shared System"
        eHerkenning = softwareSystem "eHerkenning" "Identity Provider voor bedrijven" "Existing System"
        DigiD = softwareSystem "DigiD" "Identity Provider voor burgers en ZZP-ers" "Existing System"
        EIDAS = softwareSystem "EIDAS" "Identity Provider voor Europese bedrijven" "Existing System"

        // Relationships between people and software systems
        DVMedewerker -> DVService "Start notificatie process"
        zakelijkeGebruiker -> MozFE "Beheert profiel via"

        // Relationships between containers
        MozFE -> MozBE "Gebruikt" ""
        MozBE -> IAM "Authenticeert gebruikers via" "OAUTH2"
        MozBE -> ProfielServiceBackend "Leest en bewerkt profiel informatie" ""
        MozBE -> KvkHandelsregister "Haalt bedrijf informatie op" ""
        MozBE -> KvkMijnOrganisaties "Haalt organisaties op." ""
        MozBE -> DVOmcService  "Verzamelt contactmomenten" ""

        // ProfielService
        ProfielServiceBackend -> profielServiceDatabase "Leest en bewerkt profiel informatie"
        ProfielServiceBackend -> VerificatieServiceBackend "verifieert email adressen via"

        // VerificatieService
        VerificatieServiceBackend -> VerifiecatieServiceDatabase "Slaat gegevens op in" ""
        VerificatieServiceBackend -> NotifyNL "Verstuurt notificatie via" ""

        // IAM
        IAM -> eHerkenning "Gebruikt als IDP" "OAUTH2"
        IAM -> DigiD "Gebruikt als IDP" "OAUTH2"
        IAM -> EIDAS "Gebruikt als IDP" "OAUTH2"
        iamService -> iamDatabase "Slaat gegevens op in"

        // OMC (decentrale regie)
        DVOmcService -> DVOMCDatabase "Slaat gegevens op in" ""
        DVOmcService -> DVProfielStorage "Haalt contactgegevens op" ""
        DVOmcService -> Berichtenbox "Verstuurt kennisgeving via" ""
        DVOmcService -> NMC "Initiëren notificatie (decentrale regie)" ""

        DVService -> DVOmcService "Start notificatie" ""
        DVService -> NMC "Initiëren notificatie (centrale regie)" ""


        // Berichtenbox
        Berichtenbox -> NMC "Verstuurt kennisgeving" ""
        Berichtenbox -> ProfielServiceBackend "Haalt profiel informatie op" ""


        // Notificatiedienst
        NMC -> NotifyNL "Verstuurt notificatie, vraagt status op" "REST, bearer-JWT"
        NotifyNL -> NMC "Delivery receipt (async)" ""
        NMC -> ProfielServiceBackend "Haalt het e-mailadres op binnen de verzendtaak" "REST"
        NMC -> notificatiedatabase "State machine, taken en eventlog in één transactie" ""
        NMC -> Sleutelvoorziening "Haalt de KEK en de pepper op bij het opstarten (nog te bouwen)" ""
        NMC -> FSCManager "Haalt de publieke sleutels op (JWKS)" "HTTPS"
        NMC -> LDV "Schrijft verwerkingsregistraties" ""
        NMC -> DVOmcService "Notificatiestatus (optionele webhook)" "webhook, CloudEvents (NL GOV), bearer-JWT"
        NMC -> DVService "Notificatiestatus (optionele webhook)" "webhook, CloudEvents (NL GOV), bearer-JWT"
        DVOmcService -> NMC "Leest eventfeed en bevestigt" "REST over FSC"
        DVService -> NMC "Leest eventfeed en bevestigt" "REST over FSC"
        NotifyNL -> zakelijkeGebruiker "Verstuurt e-mail/SMS" ""

        // NMC componenten: koppelvlakken
        DVService -> CentraleNotificatieController "Aanname (identificerend nummer)" ""
        DVOmcService -> DecentraleNotificatieController "Aanname (e-mailadres)" ""
        DVService -> NotificatiestatusFeed "Leest events met cursor, bevestigt" ""
        DVOmcService -> NotificatiestatusFeed "Leest events met cursor, bevestigt" ""
        DVService -> NotificatieStatusController "Status, zoeken, annuleren (nog te bouwen)" ""
        DVOmcService -> NotificatieStatusController "Status, zoeken, annuleren (nog te bouwen)" ""
        DVService -> Contactherstel "Start contactherstel, vraagt de stand op, rondt af of trekt in (nog te bouwen)" ""
        NotifyNL -> AfleverstatusCallback "Delivery receipt (async)" ""
        NotificatiestatusWebhook -> DVOmcService "Notificatiestatus" "webhook, CloudEvents (NL GOV), bearer-JWT"
        NotificatiestatusWebhook -> DVService "Notificatiestatus" "webhook, CloudEvents (NL GOV), bearer-JWT"

        // NMC componenten: toegang
        CentraleNotificatieController -> Toegangscontrole "Krijgt de dienstverlener van de aanroep" ""
        DecentraleNotificatieController -> Toegangscontrole "Krijgt de dienstverlener van de aanroep" ""
        NotificatiestatusFeed -> Toegangscontrole "Krijgt de dienstverlener van de aanroep" ""
        Toegangscontrole -> Dienstverlenerregister "Zoekt de dienstverlener op bij het OIN" ""
        Toegangscontrole -> FSCManager "Haalt de publieke sleutels op (JWKS)" "HTTPS"
        Dienstverlenerregister -> notificatiedatabase "Leest dienstverlener" ""

        // NMC componenten: levenscyclus
        CentraleNotificatieController -> Statusbeheer "Aanname: notificatie, eerste taak en eerste event in één transactie" ""
        DecentraleNotificatieController -> Statusbeheer "Aanname: notificatie, eerste taak en eerste event in één transactie" ""
        CentraleNotificatieController -> Dienstverlenerregister "Leest het quotum" ""
        DecentraleNotificatieController -> Dienstverlenerregister "Leest het quotum" ""
        NotificatiestatusWebhook -> Dienstverlenerregister "Leest webhook" ""
        CentraleNotificatieController -> Sleutelbeheer "Versleutelt nummer en personalisation" ""
        DecentraleNotificatieController -> Sleutelbeheer "Versleutelt e-mailadres en personalisation" ""
        CentraleNotificatieController -> LDV "Schrijft een verwerkingsregistratie per aanname" ""
        DecentraleNotificatieController -> LDV "Schrijft een verwerkingsregistratie per aanname" ""
        NotificatiestatusFeed -> LDV "Schrijft een verwerkingsregistratie per opgevraagde pagina" ""
        AfleverstatusCallback -> notificatiedatabase "Slaat de receipt op als taak" ""
        Verzendverwerker -> notificatiedatabase "Claimt taken (SKIP LOCKED, verdeeld over DV's, verzendbudget); rondt af, stelt uit of markeert mislukt" ""
        Verzendverwerker -> Statusbeheer "Voert overgang uit (in-verzending, nieuwe poging, verzonden, receipts, vaststellen, verlopen)" ""
        Verzendverwerker -> Sleutelbeheer "Ontsleutelt binnen de verzendtaak; herwrapt sleutels met een nieuwe KEK" ""
        Verzendverwerker -> NotificatiestatusWebhook "Voert terugkoppeltaak uit" ""
        Verzendverwerker -> LDV "Schrijft verwerkingsregistraties vóór elke externe aanroep (nog te bouwen)" ""
        Verzendverwerker -> ProfielAdapter "E-mailadres ophalen (centrale regie)" ""
        Verzendverwerker -> Verzendadapter "Laat versturen; zoekt op reference na een herclaim" ""
        Verzendverwerker -> AfleverstatusNavraag "Voert navraagtaak uit" ""
        AfleverstatusNavraag -> Verzendadapter "Vraagt status op" ""
        AfleverstatusNavraag -> Statusbeheer "Overgang bij late of ontbrekende receipt" ""
        Statusbeheer -> notificatiedatabase "FOR UPDATE vóór elke overgang; status, versie en event; trigger toetst de versie en het event" ""
        NotificatiestatusFeed -> notificatiedatabase "Leest eventlog onder het watermerk; schrijft de bevestiging" ""
        NotificatiestatusWebhook -> notificatiedatabase "Leest eventlog per DV onder het watermerk vanaf de leverpositie; schrijft de leverpositie" ""
        Sleutelbeheer -> Sleutelvoorziening "Haalt de KEK op bij het opstarten (nog te bouwen)" ""

        // NMC componenten: adapters
        ProfielAdapter -> ProfielServiceBackend "Haalt het e-mailadres op" "REST"
        Verzendadapter -> NotifyNL "Verstuurt notificatie, zoekt op reference, vraagt status op" "REST, bearer-JWT"

        // Deployment groups
        deploymentEnvironment "Ontwikkelomgeving" {
            deploymentNode "LOGIUS-O-ENVIRONMENT" "" "Ergens" {
                deploymentNode "Logius" "" "iets:latest" {
                    softwareSystemInstance Berichtenbox
                    containerInstance NotifyNL
                    containerInstance ProfielServiceBackend
                    containerInstance NMC
                    containerInstance notificatiedatabase
                }
            }
            deploymentNode "DV-O-ENVIRONMENT" "" "Ergens" {
                deploymentNode "DV" "" "iets:latest" {
                    containerInstance DVOmcService
                    containerInstance DVService
                }
            }
            deploymentNode "LOGIUS-MOZ-ONT" "" "ODCN" {
                deploymentNode "client-zakelijk" "" "nodejs/react" {
                    containerInstance MozBE
                }
                deploymentNode "iam-deployment" "" "iam:latest" {
                    softwareSystemInstance IAM
                    containerInstance iamService
                    containerInstance iamDatabase
                }
            }
            deploymentNode "eHerkenning-ONT" "" "OAUTH-2" {
                deploymentNode "eHerkenning-deployment" "" "Keycloak" {
                    softwareSystemInstance eHerkenning
                }
            }
        }
        deploymentEnvironment "Profielservicedeployment" {
                deploymentNode "LOGIUS-O-ENVIRONMENT" "" "Ergens" {
                    deploymentNode "Logius" "" "iets:latest" {
                        containerInstance ProfielServiceDatabase
                        containerInstance ProfielServiceBackend
                    }
                }
        }
    }




    views {
        systemLandscape "SysteemLandschap" "Systeem Landschap diagram" {
            include *
            autoLayout
        }
        systemContext MOZA "MOZAContext" {
            include *
            autoLayout
        }

        systemContext ProfielService "ProfielServiceContext" {
            include *
            autoLayout
        }
        systemContext NotificatieService "NotificatieServiceContext" {
            include *
            autoLayout
        }
        systemContext VerificatieService "VerificatieServiceContext" {
            include *
            autoLayout
        }
        systemContext Berichtenbox "BerichtenboxContext" {
            include *
            autoLayout
        }

        systemContext IAM "IAMContext" {
            include *
            autoLayout
        }

        container MOZA "MOZAContainer" {
            include *
            autoLayout
        }

        container DV "DVContainer" {
            include *
            autoLayout
        }

        container ProfielService "ProfielServiceContainer" {
            include *
            autoLayout
        }

        container NotificatieService "NotificatieServiceContainer" {
            include *
            autoLayout
        }

        component NMC "NMCComponents" "Componenten binnen het Notificatie Management Component" {
            include *
            autoLayout
        }

        dynamic NMC "NMCVerzending" "Verzending, receipt en overgang (centrale regie, geslaagde aflevering)" {
            DVService -> CentraleNotificatieController "Aanname (identificerend nummer)"
            CentraleNotificatieController -> Toegangscontrole "Krijgt de dienstverlener van de aanroep (FSC-toegangstoken getoetst)"
            Toegangscontrole -> Dienstverlenerregister "Zoekt de dienstverlener op bij het OIN"
            CentraleNotificatieController -> Dienstverlenerregister "Leest het quotum"
            CentraleNotificatieController -> Sleutelbeheer "Versleutelt nummer en personalisation"
            CentraleNotificatieController -> Statusbeheer "Notificatie, verzendtaak en eerste event in één transactie; 202"
            Verzendverwerker -> notificatiedatabase "Claimt de verzendtaak (SKIP LOCKED, verzendbudget)"
            Verzendverwerker -> Statusbeheer "Overgang aangenomen naar in-verzending, met een geplande poging, in een eigen transactie"
            Verzendverwerker -> Sleutelbeheer "Ontsleutelt nummer en personalisation"
            Verzendverwerker -> ProfielAdapter "E-mailadres ophalen"
            Verzendverwerker -> Verzendadapter "Laat versturen (reference = poging)"
            Verzendadapter -> NotifyNL "POST; 201 met NotifyNL-id"
            Verzendverwerker -> Statusbeheer "Overgang in-verzending naar verzonden; taak afgerond; plant de navraagtaak"
            NotifyNL -> AfleverstatusCallback "Delivery receipt: delivered"
            AfleverstatusCallback -> notificatiedatabase "Slaat de receipt op als taak zonder e-mailadres (reference = poging); 204"
            Verzendverwerker -> notificatiedatabase "Claimt de receipttaak"
            Verzendverwerker -> Statusbeheer "Overgang verzonden naar bezorgd; plant de vaststeltaak"
            Verzendverwerker -> notificatiedatabase "Claimt de vaststeltaak na de vaststellingstermijn (due)"
            Verzendverwerker -> Statusbeheer "Overgang bezorgd naar definitief-bezorgd"
            DVService -> NotificatiestatusFeed "Leest events met cursor; bevestigt"
            NotificatiestatusFeed -> notificatiedatabase "Leest eventlog onder het watermerk; schrijft de bevestiging"
            autoLayout
        }


        container VerificatieService "VerificatieServiceContainer" {
            include *
            autoLayout
        }

        deployment * "Ontwikkelomgeving" "Ontwikkelomgeving" "Omgeving voor MOZ"  {
            include *
            autoLayout
        }

        deployment ProfielService "Profielservicedeployment" "ProfielServiceDeployment" "Omgeving voor MOZ"  {
            include *
            autoLayout
        }

        styles {
            element "Existing System" {
                background #bbbbbb
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "Shared System" {
                background #ffb612
                color #000000
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "MOZa" {
                background #E8A33D
                color #000000
            }
            element "Nog te bouwen" {
                border dashed
                opacity 70
            }
            element "Person" {
                background #08427b
                color #ffffff
                shape Person
            }
            element "Database" {
                shape Cylinder
            }
            element "Object Store" {
                shape Folder
            }
            element "Front-End" {
                shape WebBrowser
            }

            element "Refine" {
                background #990000
            }
        }
    }
}
