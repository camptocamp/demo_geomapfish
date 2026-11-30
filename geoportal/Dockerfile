ARG GEOMAPFISH_VERSION
ARG GEOMAPFISH_MAIN_MINOR_VERSION

FROM ghcr.io/camptocamp/geomapfish-tools:${GEOMAPFISH_VERSION} AS builder
LABEL maintainer Camptocamp "info@camptocamp.com"

COPY requirements.txt /tmp/requirements.txt
RUN --mount=type=cache,target=/root/.cache \
    python3 -m pip install --disable-pip-version-check --requirement=/tmp/requirements.txt

WORKDIR /app
COPY webpack.*.js Makefile CONST_Makefile /app/
COPY geomapfish_geoportal/static-ngeo /app/geomapfish_geoportal/static-ngeo
RUN make apps

COPY . /app

RUN make build
RUN mv webpack.apps.js webpack.apps.js.tmpl \
    && ln --symbolic /usr/lib/node_modules/ .

ENTRYPOINT [ "/usr/bin/eval-templates" ]
CMD [ "webpack", "serve", "--open", "--mode=development", "--watch", "--no-inline" ]

###############################################################################

FROM ghcr.io/camptocamp/geomapfish:${GEOMAPFISH_MAIN_MINOR_VERSION} AS runner

#RUN apt update
#RUN apt install --yes gcc python3.7-dev
COPY requirements.txt /tmp/requirements.txt
RUN --mount=type=cache,target=/root/.cache \
    python3 -m pip install --disable-pip-version-check --requirement=/tmp/requirements.txt

WORKDIR /app
COPY . /app
# Workaround, see:https://github.com/moby/moby/issues/37965
RUN true
COPY --from=builder /opt/c2cgeoportal/geoportal/node_modules/ngeo/dist/vendor.* /etc/static-ngeo/
COPY --from=builder /opt/c2cgeoportal/geoportal/node_modules/ngeo/dist/*_alt.* /etc/static-ngeo/
COPY --from=builder /etc/static-ngeo/* /etc/static-ngeo/
COPY --from=builder /app/alembic.ini /app/alembic.yaml ./
RUN chmod go+w /etc/static-ngeo/

RUN --mount=type=cache,target=/root/.cache \
    python3 -m pip install --disable-pip-version-check --editable=/app/ \
    && python3 -m compileall -q /venv/lib/python3.* \
        -x '/(ptvsd|.*pydev.*|networkx|scaffolds|yaml_include)/' \
    && python3 -m compileall -q "/app/geomapfish_geoportal" -x "/app/geomapfish_geoportal/static".* \
    && pip freeze > /requirements.txt \
    && chmod go+w "/app/geomapfish_geoportal" "/app/geomapfish_geoportal/authentication.py" "/app/geomapfish_geoportal/multi_tenant.py" "/app/geomapfish_geoportal/dev.py"

ARG GIT_HASH
RUN c2cwsgiutils-genversion ${GIT_HASH}

ARG PGSCHEMA
ENV PGSCHEMA=${PGSCHEMA}

ENTRYPOINT [ "/usr/bin/eval-templates" ]
CMD ["gunicorn", "--paste=/app/production.ini"]

ENV VISIBLE_ENTRY_POINT=/ \
    AUTHTKT_TIMEOUT=86400 \
    AUTHTKT_REISSUE_TIME=9000 \
    AUTHTKT_MAXAGE=86400 \
    AUTHTKT_COOKIENAME=auth_tkt \
    AUTHTKT_HTTP_ONLY=True \
    AUTHTKT_SECURE=True \
    AUTHTKT_SAMESITE=Lax \
    BASICAUTH=False \
    LOG_LEVEL=INFO \
    C2CGEOPORTAL_LOG_LEVEL=INFO \
    C2CWSGIUTILS_LOG_LEVEL=INFO \
    GUNICORN_LOG_LEVEL=INFO \
    SQL_LOG_LEVEL=WARNING \
    DOGPILECACHE_LOG_LEVEL=INFO \
    OTHER_LOG_LEVEL=WARNING \
    DEVELOPMENT=0 \
    LOG_TYPE=console

# Run as the www-data user instead of root (Trivy DS-0002), the geomapfish image
# adds www-data to the root group and /etc/static-ngeo is group-writable
USER www-data
