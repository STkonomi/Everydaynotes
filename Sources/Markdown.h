#include <stdlib.h>
#include <string.h>
extern void cmark_gfm_core_extensions_ensure_registered(void);
extern void *cmark_parser_new(int);
extern void *cmark_find_syntax_extension(const char *);
extern int cmark_parser_attach_syntax_extension(void *,void *);
extern void cmark_parser_feed(void *, const char *, size_t);
extern void *cmark_parser_finish(void *);
extern void *cmark_parser_get_syntax_extensions(void *);
extern char *cmark_render_html(void *,int,void *);
extern void cmark_node_free(void *);
extern void cmark_parser_free(void *);
static inline char *paper_html(const char *text) {
    cmark_gfm_core_extensions_ensure_registered();
    void *parser=cmark_parser_new(0);
    if (!parser) return NULL;
    const char *ext[]={"table","tasklist","strikethrough","autolink"};
    for(int i=0;i<4;i++){
        void *p=cmark_find_syntax_extension(ext[i]);
        if(p) cmark_parser_attach_syntax_extension(parser,p);
    }
    cmark_parser_feed(parser,text,strlen(text));
    void *doc=cmark_parser_finish(parser);
    char *out=doc?cmark_render_html(doc,0,cmark_parser_get_syntax_extensions(parser)):NULL;
    if(doc) cmark_node_free(doc);
    cmark_parser_free(parser);
    return out;
}
