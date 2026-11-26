FROM httpd:2.4-alpine

RUN apk add --no-cache curl jq

COPY httpd-custom.conf    /usr/local/apache2/conf/extra/httpd-custom.conf
COPY index.html.template  /opt/index.html.template
COPY entrypoint.sh        /entrypoint.sh

RUN echo "Include conf/extra/httpd-custom.conf" >> /usr/local/apache2/conf/httpd.conf \
 && chmod +x /entrypoint.sh

EXPOSE 80
ENTRYPOINT ["/entrypoint.sh"]
CMD ["httpd-foreground"]
