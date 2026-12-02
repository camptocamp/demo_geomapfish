ARG GEOMAPFISH_VERSION
ARG GEOMAPFISH_MAIN_MINOR_VERSION

FROM ghcr.io/camptocamp/geomapfish-tools:${GEOMAPFISH_VERSION} AS builder

ENV VARS_FILE=vars.yaml
ENV CONFIG_VARS sqlalchemy.url sqlalchemy.pool_recycle sqlalchemy.pool_size sqlalchemy.max_overflow \
    sqlalchemy_slave.url sqlalchemy_slave.pool_recycle sqlalchemy_slave.pool_size \
    sqlalchemy_slave.max_overflow schema schema_static enable_admin_interface \
    default_locale_name servers layers cache admin_interface getitfixed functionalities \
    raster shortener hide_capabilities tinyowsproxy resourceproxy print_url print_get_redirect \
    checker check_collector default_max_age package srid \
    reset_password fulltextsearch global_headers headers authorized_referers hooks stats db_chooser \
    dbsessions urllogin host_forward_host headers_whitelist headers_blacklist \
    smtp c2c.base_path welcome_email feedback altcha \
    lingva_extractor interfaces_config interfaces devserver_url api authentication intranet metrics pdfreport \
    vector_tiles i18next main_ogc_server static_files http_options

COPY . /tmp/config/

ARG SIMPLE
ENV SIMPLE=$SIMPLE

RUN build-l10n "geomapfish"

ARG PGSCHEMA
ENV PGSCHEMA=$PGSCHEMA

RUN \
    cd /tmp/config/geoportal/ \
    && [ "${SIMPLE}" == "TRUE" ] || rm -f geomapfish_geoportal/*.py \
    && c2c-template --vars ${VARS_FILE} \
        --get-config geomapfish_geoportal/config.yaml \
        ${CONFIG_VARS} \
    && pykwalify --data-file geomapfish_geoportal/config.yaml \
        --schema-file CONST_config-schema.yaml \
    && rm CONST_* vars.yaml \
    && qgisserver-plugin-config geomapfish_geoportal/config.yaml ../qgisserver/geomapfish.yaml.tmpl

###############################################################################

FROM ghcr.io/camptocamp/geomapfish-config:${GEOMAPFISH_MAIN_MINOR_VERSION} AS gmf_config

ARG PGSCHEMA
ENV PGSCHEMA=$PGSCHEMA

COPY --from=builder /tmp/config/ /tmp/config/

RUN \
    mvif /tmp/config/mapserver /etc/ \
    && mvif /tmp/config/tilegeneration /etc/ \
    && mvif /tmp/config/qgisserver /etc/qgisserver \
    && mvif /tmp/config/haproxy/* /etc/haproxy/ \
    && mkdir --parent /usr/local/tomcat/webapps/ROOT/ \
    && mvif /tmp/config/print /tmp/config/print/print-apps /usr/local/tomcat/webapps/ROOT/ \
    && mv /tmp/config/geoportal/geomapfish_geoportal/ /etc/geomapfish/ \
    && ( mv /tmp/config/geoportal/* /etc/geomapfish/ || true ) \
    && chmod g+w -R \
        /etc/geomapfish \
        /etc/mapserver \
        /etc/qgisserver \
        /etc/tilegeneration \
        /usr/local/tomcat/webapps/ROOT/print-apps \
        /etc/haproxy_dev \
        /etc/haproxy \
    && adduser www-data root \
    && sed 's#bind :80#bind *:443 ssl crt /etc/haproxy_dev/localhost.pem#g' /etc/haproxy/haproxy.cfg.tmpl \
        > /etc/haproxy_dev/haproxy.cfg.tmpl \
    && echo '    http-request set-header X-Forwarded-Proto https' >> /etc/haproxy_dev/haproxy.cfg.tmpl

VOLUME /etc/geomapfish \
    /etc/mapserver \
    /etc/qgisserver \
    /etc/tilegeneration \
    /usr/local/tomcat/webapps/ROOT/print-apps \
    /etc/haproxy_dev \
    /etc/haproxy

<<<<<<< ours
###############################################################################

FROM node:22-slim AS webcomponent-build

WORKDIR /app
COPY package.json package-lock.json ./

RUN npm install --ignore-scripts

COPY tsconfig.json vite.config.ts ./
COPY webcomponents/ ./webcomponents/
RUN NODE_ENV=production npm run build

###############################################################################

FROM node:22-slim AS ui-build

WORKDIR /app
COPY ui/package.json ui/package-lock.json ./

RUN npm install --ignore-scripts

COPY ui/ ./
RUN NODE_ENV=production npm run build

###############################################################################

FROM node:22-slim AS geogirafe-build

WORKDIR /app
COPY geogirafe/package.json geogirafe/package-lock.json ./

RUN npm install --ignore-scripts

COPY geogirafe/ ./
ARG VISIBLE_ENTRY_POINT="/"
RUN NODE_ENV=production npm run build -- --base=${VISIBLE_ENTRY_POINT}static-frontend/geogirafe/

###############################################################################

FROM gmf_config AS config

COPY --from=webcomponent-build /app/dist/ /etc/geomapfish/static/custom/

COPY --from=ui-build /app/dist/* /etc/static-frontend/
COPY --from=ui-build /app/node_modules/ngeo/dist/fa-* /etc/static-frontend/

COPY --from=geogirafe-build /app/dist/app /etc/static-frontend/geogirafe

VOLUME /etc/static-frontend/
=======
# Run as the www-data user instead of root (Trivy DS-0002), the config image
# adds www-data to the root group and the configuration directories are
# group-writable
USER www-data
>>>>>>> theirs
