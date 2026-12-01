# Imagen base desde ECR Public, el espejo de AWS de las imagenes
# oficiales de Docker. Docker Hub limita las descargas anonimas por IP,
# y CodeBuild corre en IPs compartidas de AWS: tirando de Docker Hub la
# build falla con "429 Too Many Requests" de forma intermitente.
FROM public.ecr.aws/docker/library/httpd:2.4-alpine

RUN apk add --no-cache curl jq

COPY httpd-custom.conf    /usr/local/apache2/conf/extra/httpd-custom.conf
COPY index.html.template  /opt/index.html.template
COPY entrypoint.sh        /entrypoint.sh

RUN echo "Include conf/extra/httpd-custom.conf" >> /usr/local/apache2/conf/httpd.conf \
 && chmod +x /entrypoint.sh

EXPOSE 80
ENTRYPOINT ["/entrypoint.sh"]
CMD ["httpd-foreground"]
